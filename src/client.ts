/**
 * Typed client for AnkiWeb's protobuf-over-HTTP API.
 *
 * Every endpoint is `POST https://<host>/svc/<group>/<action>` with
 * `Content-Type: application/octet-stream` and a protobuf-encoded body.
 *
 * Host routing is strict — this is the single most common source of 404s:
 *
 *   ankiweb.net    account, decks, search, shared, radmin
 *   ankiuser.net   study, editor
 *
 * The two hosts also issue **different** session cookies, so a Client keeps
 * one cookie per host (see CookieJar).
 */
import type { DescMessage, MessageInitShape, MessageShape } from "@bufbuild/protobuf";
import { create, toBinary, fromBinary } from "@bufbuild/protobuf";
import * as pb from "./proto/ankiweb_pb.js";
import { CookieJar } from "./cookies.js";

export const HOST_WEB = "ankiweb.net";
export const HOST_STUDY = "ankiuser.net";

/** Endpoint groups served by ankiuser.net; everything else lives on ankiweb.net. */
const STUDY_GROUPS = new Set(["study", "editor"]);
const REDIRECT_STATUSES = new Set([301, 302, 303, 307, 308]);

export interface AnkiWebOptions {
  /** Override the web host (default https://ankiweb.net). */
  baseUrl?: string;
  /** Override the study/editor host (default https://ankiuser.net). */
  studyUrl?: string;
  /** Raw `Cookie:` header value, applied to both hosts. */
  cookie?: string;
  /** Per-host cookie headers, e.g. { "ankiweb.net": "ankiweb=…", "ankiuser.net": "ankiweb=…" }. */
  cookies?: Record<string, string>;
  /** Custom fetch implementation. */
  fetch?: typeof fetch;
  /** Milliseconds before a request is aborted (default 30s). */
  timeoutMs?: number;
  /** Extra headers merged into every request. */
  headers?: Record<string, string>;
}

export class AnkiWebError extends Error {
  constructor(
    message: string,
    readonly status: number,
    readonly body?: string,
    readonly path?: string,
  ) {
    super(message);
    this.name = "AnkiWebError";
  }
}

export class AnkiWeb {
  readonly webUrl: string;
  readonly studyUrl: string;
  readonly webHost: string;
  readonly studyHost: string;
  readonly cookies: CookieJar;
  private fetchImpl: typeof fetch;
  private timeoutMs: number;
  private extraHeaders: Record<string, string>;

  constructor(opts: AnkiWebOptions = {}) {
    this.webUrl = fixed(opts.baseUrl ?? `https://${HOST_WEB}`);
    this.studyUrl = fixed(opts.studyUrl ?? `https://${HOST_STUDY}`);
    this.webHost = hostOf(this.webUrl);
    this.studyHost = hostOf(this.studyUrl);
    this.fetchImpl = opts.fetch ?? globalThis.fetch?.bind(globalThis);
    if (!this.fetchImpl) throw new Error("No fetch available; pass opts.fetch");
    this.timeoutMs = opts.timeoutMs ?? 30_000;
    this.extraHeaders = opts.headers ?? {};

    if (opts.cookies) this.cookies = CookieJar.fromRecord(opts.cookies);
    else if (opts.cookie) this.cookies = CookieJar.fromHeader(opts.cookie, [...new Set([this.webHost, this.studyHost])]);
    else this.cookies = new CookieJar();
  }

  // ───────────────────────────── transport ─────────────────────────────

  /** URL for a `/svc/...` path, routed to the correct host. */
  urlFor(path: string): string {
    return this.baseForPath(path) + path;
  }

  /** Which host serves a `/svc/<group>/<action>` path. */
  hostFor(path: string): string {
    return isStudyPath(path) ? this.studyHost : this.webHost;
  }

  private baseForPath(path: string): string {
    return isStudyPath(path) ? this.studyUrl : this.webUrl;
  }

  /** The base URL belonging to `host`. */
  originFor(host: string): string {
    return host === this.studyHost ? this.studyUrl : this.webUrl;
  }

  /** POST a protobuf message and decode the reply. */
  async rpc<Req extends DescMessage, Res extends DescMessage>(
    path: string,
    reqType: Req,
    resType: Res,
    body: MessageInitShape<Req> = {} as MessageInitShape<Req>,
    init?: { signal?: AbortSignal; host?: string },
  ): Promise<MessageShape<Res>> {
    const bytes = await this.raw(path, toBinary(reqType, create(reqType, body)), init);
    return fromBinary(resType, bytes) as MessageShape<Res>;
  }

  /** Low-level: POST raw protobuf bytes, return raw response bytes. */
  async raw(path: string, body?: Uint8Array, init?: { signal?: AbortSignal; host?: string }): Promise<Uint8Array> {
    const host = init?.host ?? this.hostFor(path);
    const origin = init?.host !== undefined ? this.originFor(host) : this.baseForPath(path);
    const res = await this.send(`${origin}${path}`, {
      method: "POST",
      headers: { "Content-Type": "application/octet-stream" },
      body: body ?? new Uint8Array(0),
    }, { host, signal: init?.signal, referer: `${origin}/decks` });

    if (res.status === 403) {
      throw new AnkiWebError(`Not authenticated (403) for ${host}${path}.`, 403, await safeText(res), path);
    }
    if (!res.ok) {
      const text = await safeText(res);
      throw new AnkiWebError(`HTTP ${res.status} ${res.statusText}${text ? `: ${text}` : ""}`, res.status, text, path);
    }
    return new Uint8Array(await res.arrayBuffer());
  }

  /** Perform a GET request (for the few query-string endpoints). */
  async get(path: string, query: Record<string, string | number | bigint> = {}, init?: { host?: string }) {
    const host = init?.host ?? this.hostFor(path);
    const origin = init?.host !== undefined ? this.originFor(host) : this.baseForPath(path);
    const qs = new URLSearchParams();
    for (const [k, v] of Object.entries(query)) qs.set(k, String(v));
    const url = `${origin}${path}${qs.size ? `?${qs}` : ""}`;
    const res = await this.send(url, { method: "GET" }, { host, referer: `${origin}/` });
    if (!res.ok) {
      const text = await safeText(res);
      throw new AnkiWebError(`HTTP ${res.status} ${res.statusText}${text ? `: ${text}` : ""}`, res.status, text, path);
    }
    return new Uint8Array(await res.arrayBuffer());
  }

  /** GET + protobuf-decode. */
  async rpcGet<Res extends DescMessage>(
    path: string,
    resType: Res,
    query: Record<string, string | number | bigint> = {},
    init?: { host?: string },
  ): Promise<MessageShape<Res>> {
    return fromBinary(resType, await this.get(path, query, init)) as MessageShape<Res>;
  }

  // ─────────────────────────────── auth ───────────────────────────────

  /**
   * Log in with username/password and populate the per-host cookie jar.
   *
   * The web app does this in two steps:
   *   1. POST /svc/account/login on the web host                 → { status, token }
   *   2. GET  /account/ankiuser-login?t=<token> on the study host → redirects and Set-Cookie
   */
  async login(username: string, password: string) {
    const res = await this.rpc("/svc/account/login", pb.AccountLoginRequestSchema, pb.AccountLoginResponseSchema, {
      username,
      password,
    });
    if (res.status === pb.LoginResponseStatus.AUTHENTICATED && res.token) {
      await this.adoptLoginToken(res.token);
    }
    return res;
  }

  /**
   * Walk the `/account/ankiuser-login?t=…` redirect chain, collecting the
   * cookies each hop sets. This is what turns a login token into a session.
   */
  async adoptLoginToken(token: string): Promise<void> {
    let url: URL;
    let serviceOrigins: Set<string>;
    try {
      url = new URL(this.studyUrl);
      serviceOrigins = new Set([url.origin, new URL(this.webUrl).origin]);
      url.pathname = `${url.pathname.replace(/\/+$/, "")}/account/ankiuser-login`;
      url.search = `t=${encodeURIComponent(token)}`;
      url.hash = "";
    } catch {
      throw new AnkiWebError("Invalid login token exchange URL.", 0);
    }

    for (let hop = 0; hop < 8; hop++) {
      if ((url.protocol !== "https:" && url.protocol !== "http:") ||
          !serviceOrigins.has(url.origin) || url.username || url.password) {
        throw new AnkiWebError("Unsafe login token exchange URL.", 0);
      }

      let res: Response;
      try {
        res = await this.send(url.toString(), {
          method: "GET",
          redirect: "manual",
          headers: { Accept: "text/html", Origin: url.origin },
        }, { host: url.hostname, referer: `${url.origin}/` });
      } catch {
        // Fetch errors can include the full request URL or headers.
        throw new AnkiWebError("Login token exchange request failed.", 0);
      }
      if (res.ok) return;
      if (!REDIRECT_STATUSES.has(res.status)) {
        throw new AnkiWebError(`Login token exchange failed (HTTP ${res.status}).`, res.status);
      }

      const location = res.headers.get("location");
      if (!location?.trim()) {
        throw new AnkiWebError("Login token exchange redirect is missing a location.", res.status);
      }
      let next: URL;
      try {
        next = new URL(location, url);
      } catch {
        throw new AnkiWebError("Invalid login token exchange redirect.", res.status);
      }
      if (url.protocol === "https:" && next.protocol === "http:") {
        throw new AnkiWebError("Login token exchange cannot downgrade HTTPS.", res.status);
      }
      url = next;
    }
    throw new AnkiWebError("Login token exchange redirect limit exceeded.", 0);
  }

  /** Seed the jar from a raw `Cookie:` header copied out of DevTools. */
  setCookieHeader(header: string, host?: string): void {
    for (const h of host ? [host] : [...new Set([this.webHost, this.studyHost])]) {
      this.cookies.setFromHeader(h, header);
    }
  }

  /** `{ "ankiweb.net": "…", "ankiuser.net": "…" }` — persist this to reuse later. */
  session(): Record<string, string> {
    return this.cookies.toRecord();
  }

  hasSession(): boolean {
    return !this.cookies.isEmpty();
  }

  // ─────────────────────────────── account ───────────────────────────────

  async accountStatus() {
    return this.rpc(
      "/svc/account/get-account-status",
      pb.AccountGetAccountStatusRequestSchema,
      pb.AccountGetAccountStatusResponseSchema,
    );
  }

  async getSettings() {
    return this.rpc("/svc/account/get-settings", pb.AccountGetSettingsRequestSchema, pb.AccountGetSettingsResponseSchema);
  }

  async updateSettings(fields: MessageInitShape<typeof pb.AccountUpdateSettingsRequestSchema>) {
    return this.rpc(
      "/svc/account/update-settings",
      pb.AccountUpdateSettingsRequestSchema,
      pb.AccountUpdateSettingsResponseSchema,
      fields,
    );
  }

  async totalMedia() {
    return this.rpc("/svc/account/total-media", pb.AccountTotalMediaRequestSchema, pb.AccountTotalMediaResponseSchema);
  }

  // ──────────────────────────────── decks ────────────────────────────────

  /**
   * Full deck tree with new/learn/review counts.
   * @param minutesWestOfUtc today cutoff offset; defaults to the local one.
   */
  async deckListInfo(minutesWestOfUtc?: number) {
    const minutes = minutesWestOfUtc ?? -new Date().getTimezoneOffset();
    return this.rpc(
      "/svc/decks/deck-list-info",
      pb.DecksDeckListInfoRequestSchema,
      pb.DecksDeckListInfoResponseSchema,
      { minutesWestOfUtc: minutes },
    );
  }

  async createDeck(name: string) {
    return this.rpc("/svc/decks/create-deck", pb.DecksCreateDeckRequestSchema, pb.DecksCreateDeckResponseSchema, { name });
  }

  async renameDeck(deckId: bigint | number, newName: string) {
    return this.rpc("/svc/decks/rename-deck", pb.DecksRenameDeckRequestSchema, pb.DecksRenameDeckResponseSchema, {
      deckId: BigInt(deckId),
      newName,
    });
  }

  async removeDeck(deckId: bigint | number) {
    return this.rpc("/svc/decks/remove-deck", pb.DecksRemoveDeckRequestSchema, pb.DecksRemoveDeckResponseSchema, {
      deckId: BigInt(deckId),
    });
  }

  /** Choose the deck new cards are added to. */
  async selectDeck(deckId: bigint | number) {
    return this.rpc("/svc/decks/select-deck", pb.DecksSelectDeckRequestSchema, pb.DecksSelectDeckResponseSchema, {
      deckId: BigInt(deckId),
    });
  }

  async deckShareInfo(deckId: bigint | number) {
    return this.rpc(
      "/svc/decks/deck-share-info",
      pb.DecksDeckShareInfoRequestSchema,
      pb.DecksDeckShareInfoResponseSchema,
      { deckId: BigInt(deckId) },
    );
  }

  async deckShareState() {
    return this.rpc(
      "/svc/decks/deck-share-state",
      pb.DecksDeckShareStateRequestSchema,
      pb.DecksDeckShareStateResponseSchema,
    );
  }

  // ──────────────────────────────── search ───────────────────────────────

  /** Search notes with Anki search syntax; up to 100 joined fields per note. */
  async search(query: string) {
    return this.rpc("/svc/search/search", pb.SearchRequestSchema, pb.SearchResponseSchema, { search: query });
  }

  // ──────────────────────────────── study ────────────────────────────────

  /** Next batch of due cards. Routed to ankiuser.net. */
  async studyCards(req: MessageInitShape<typeof pb.StudyCardsRequestSchema> = {}) {
    return this.rpc("/svc/study/study-cards", pb.StudyCardsRequestSchema, pb.StudyCardsResponseSchema, req);
  }

  /** Answer a card: `answerButton` is 1..4 (again/hard/good/easy). */
  async answerCard(opts: {
    cardId: bigint | number;
    answerButton: number;
    currentState?: pb.SchedulingState;
    nextState?: pb.SchedulingState;
    timeTakenMillis?: number;
    answeredAtMillis?: bigint | number;
    nextCardId?: bigint | number;
  }) {
    const now = Date.now();
    const answer = create(pb.CardAnswerSchema, {
      cardId: BigInt(opts.cardId),
      answerButton: opts.answerButton,
      timeTakenMillis: opts.timeTakenMillis ?? 0,
      answeredAtMillis: BigInt(opts.answeredAtMillis ?? now),
      currentState: opts.currentState,
      nextState: opts.nextState,
    });
    return this.studyCards({
      answer,
      nextCardId: opts.nextCardId === undefined ? undefined : BigInt(opts.nextCardId),
    });
  }

  async deckLimits() {
    return this.rpc(
      "/svc/study/get-deck-limits",
      pb.StudyGetDeckLimitsRequestSchema,
      pb.StudyGetDeckLimitsResponseSchema,
    );
  }

  async setDeckLimits(limits: MessageInitShape<typeof pb.StudySetDeckLimitsRequestSchema>) {
    return this.rpc(
      "/svc/study/set-deck-limits",
      pb.StudySetDeckLimitsRequestSchema,
      pb.StudySetDeckLimitsResponseSchema,
      limits,
    );
  }

  // ──────────────────────────────── editor ───────────────────────────────

  /** Routed to ankiuser.net. */
  async noteInfo(noteId: bigint | number) {
    return this.rpc("/svc/editor/get-note-info", pb.EditorGetNoteInfoRequestSchema, pb.EditorGetNoteInfoResponseSchema, {
      noteId: BigInt(noteId),
    });
  }

  async addOrUpdateNote(req: MessageInitShape<typeof pb.EditorAddOrUpdateRequestSchema>) {
    return this.rpc(
      "/svc/editor/add-or-update",
      pb.EditorAddOrUpdateRequestSchema,
      pb.EditorAddOrUpdateResponseSchema,
      req,
    );
  }

  /** Notetypes, decks, current ids and the fields of the current notetype. */
  async infoForAdding() {
    return this.rpc(
      "/svc/editor/get-info-for-adding",
      pb.EditorGetInfoForAddingRequestSchema,
      pb.EditorGetInfoForAddingResponseSchema,
    );
  }

  async notetypeFields(notetypeId: bigint | number) {
    return this.rpc(
      "/svc/editor/get-notetype-fields",
      pb.EditorGetNotetypeFieldsRequestSchema,
      pb.EditorGetNotetypeFieldsResponseSchema,
      { notetypeId: BigInt(notetypeId) },
    );
  }

  // ─────────────────────────── shared deck library ───────────────────────────
  // These are GET endpoints with query-string params, not protobuf POSTs.

  /** Shared deck browser. `sort`: rating | title | modified | notes | audio | images. */
  async listSharedDecks(opts: { search: string; sort?: string }) {
    return this.rpcGet("/svc/shared/list-decks", pb.SharedDeckListResponseSchema, {
      search: opts.search,
      sort: opts.sort ?? "rating",
    });
  }

  /** Shared add-on browser. */
  async listSharedAddons(opts: { search: string; sort?: string }) {
    return this.rpcGet("/svc/shared/list-addons", pb.AddonListResponseSchema, {
      search: opts.search,
      sort: opts.sort ?? "rating",
    });
  }

  /** Full page for one shared item (reviews, description, admin info…). */
  async sharedItemInfo(sharedId: bigint | number) {
    return this.rpcGet("/svc/shared/item-info", pb.SharedItemInfoResponseSchema, { sharedId });
  }

  async listMine() {
    return this.rpc(
      "/svc/shared/list-mine",
      pb.SharedListMineRequestSchema,
      pb.SharedListMineResponseSchema,
    );
  }

  async getOwnReview(sharedId: bigint | number) {
    return this.rpc(
      "/svc/shared/get-own-review",
      pb.SharedGetOwnReviewRequestSchema,
      pb.SharedGetOwnReviewResponseSchema,
      { sharedId: Number(sharedId) },
    );
  }

  async itemsByAuthor(sharedId: bigint | number) {
    return this.rpc(
      "/svc/shared/items-by-author",
      pb.SharedItemsByAuthorRequestSchema,
      pb.SharedItemsByAuthorResponseSchema,
      { sharedId: Number(sharedId) },
    );
  }

  async getAddonInfo(addonId: bigint | number) {
    return this.rpc(
      "/svc/shared/get-addon-info",
      pb.SharedGetAddonInfoRequestSchema,
      pb.SharedGetAddonInfoResponseSchema,
      { addonId: Number(addonId) },
    );
  }

  // ─────────────────────────────── plumbing ───────────────────────────────

  private async headersFor(host: string, extra: Record<string, string> = {}): Promise<Record<string, string>> {
    const headers: Record<string, string> = {
      Accept: "*/*",
      Origin: `https://${host}`,
      Referer: `https://${host}/`,
      "User-Agent":
        "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/141.0.0.0 Safari/537.36",
      ...this.extraHeaders,
      ...extra,
    };
    const cookie = this.cookies.header(host);
    if (cookie) headers.Cookie = cookie;
    return headers;
  }

  private async send(
    url: string,
    init: Pick<RequestInit, "method" | "headers" | "body" | "redirect">,
    opts: { host: string; signal?: AbortSignal; referer?: string },
  ): Promise<Response> {
    const ctrl = new AbortController();
    const timer = setTimeout(() => ctrl.abort(), this.timeoutMs);
    const onAbort = () => ctrl.abort();
    opts.signal?.addEventListener("abort", onAbort, { once: true });

    const headers = await this.headersFor(opts.host, {
      ...((init.headers as Record<string, string>) ?? {}),
      ...(opts.referer ? { Referer: opts.referer } : {}),
    });

    try {
      const res = await this.fetchImpl(url, { ...init, headers, signal: ctrl.signal });
      this.captureCookies(opts.host, res);
      return res;
    } finally {
      clearTimeout(timer);
      opts.signal?.removeEventListener("abort", onAbort);
    }
  }

  private captureCookies(host: string, res: Response): void {
    const lines = res.headers.getSetCookie?.() ?? [];
    if (lines.length) this.cookies.setFromSetCookie(host, lines);
  }
}

function isStudyPath(path: string): boolean {
  return STUDY_GROUPS.has(path.split("/")[2] ?? "");
}

function fixed(url: string): string {
  return url.replace(/\/+$/, "");
}

function hostOf(url: string): string {
  try {
    return new URL(url).hostname;
  } catch {
    return url.replace(/^https?:\/\//, "").replace(/\/.*$/, "");
  }
}

async function safeText(res: Response): Promise<string> {
  try {
    return await res.text();
  } catch {
    return "";
  }
}

export { pb };
