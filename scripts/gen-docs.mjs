#!/usr/bin/env node
/**
 * Generate docs/API.md from proto/ankiweb.proto + the endpoint table.
 * Run: npm run docs
 */
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";
import path from "node:path";

const root = path.resolve(import.meta.dirname, "..");
const proto = readFileSync(path.join(root, "proto/ankiweb.proto"), "utf8");

// ── endpoints, in the order the AnkiWeb frontend calls them ─────────────────
const ENDPOINTS = [
  ["account", "get-account-status", "AccountGetAccountStatus", "Is the session cookie valid?"],
  ["account", "login", "AccountLogin", "Email + password → token (then `GET https://ankiuser.net/account/ankiuser-login?t=…`)"],
  ["account", "get-settings", "AccountGetSettings", "Current email"],
  ["account", "update-settings", "AccountUpdateSettings", "Change password or email"],
  ["account", "total-media", "AccountTotalMedia", "Bytes used by media"],
  ["account", "signup", "AccountSignup", "Create an account"],
  ["account", "reset-password", "AccountResetPassword", "Send reset mail / set new password"],
  ["account", "verify-email", "AccountVerifyEmail", "Redeem an email verification token"],
  ["account", "resend-verification", "AccountResendVerification", "Resend the verification mail"],
  ["account", "check-terms", "AccountCheckTerms", "Has the user accepted the terms?"],
  ["account", "confirm-terms", "AccountConfirmTerms", "Accept the terms"],
  ["account", "remove-account", "AccountRemoveAccount", "Delete the account"],
  ["decks", "deck-list-info", "DecksDeckListInfo", "★ Full deck tree with due counts"],
  ["decks", "create-deck", "DecksCreateDeck", "Create a deck (:: for nesting)"],
  ["decks", "rename-deck", "DecksRenameDeck", "Rename a deck"],
  ["decks", "remove-deck", "DecksRemoveDeck", "Delete a deck"],
  ["decks", "select-deck", "DecksSelectDeck", "Set the deck new cards go into"],
  ["decks", "deck-share-info", "DecksDeckShareInfo", "Upload metadata for a deck"],
  ["decks", "deck-share", "DecksDeckShare", "Publish a deck to the shared library"],
  ["decks", "deck-share-state", "DecksDeckShareState", "Does this deck have a shared copy?"],
  ["search", "search", "Search", "★ Anki search syntax → note ids + joined fields"],
  ["study", "study-cards", "StudyCards", "★ Next cards, and submit an answer"],
  ["study", "get-deck-limits", "StudyGetDeckLimits", "Daily new/review limits"],
  ["study", "set-deck-limits", "StudySetDeckLimits", "Change the daily limits"],
  ["study", "upgrade-scheduler", "StudyUpgradeScheduler", "One-time SM-2 → FSRS scheduler upgrade"],
  ["editor", "get-info-for-adding", "EditorGetInfoForAdding", "Notetypes + decks + fields for the Add screen"],
  ["editor", "get-note-info", "EditorGetNoteInfo", "Fields and tags of one note"],
  ["editor", "get-notetype-fields", "EditorGetNotetypeFields", "Field definitions of a notetype"],
  ["editor", "add-or-update", "EditorAddOrUpdate", "Create a note, or edit an existing one"],
  ["shared", "list-decks", "SharedDeckList", `?search=&sort=`],
  ["shared", "list-addons", "AddonList", `?search=&sort=`],
  ["shared", "item-info", "SharedItemInfo", `?sharedId=`],
  ["shared", "list-mine", "SharedListMine", "Your uploads and reviews"],
  ["shared", "get-own-review", "SharedGetOwnReview", "Your review of an item"],
  ["shared", "set-own-review", "SharedSetOwnReview", "Post / update a review"],
  ["shared", "reply-to-review", "SharedReplyToReview", "Reply to someone's review"],
  ["shared", "items-by-author", "SharedItemsByAuthor", "Other items by the same author"],
  ["shared", "get-addon-info", "SharedGetAddonInfo", "Add-on description + version branches"],
  ["shared", "remove-item", "SharedRemoveItem", "Unshare an item"],
  ["shared", "report-copyright", "SharedReportCopyright", "Copyright complaint"],
  ["shared", "upload-addon", "AddonUpload", "Upload an add-on zip"],
];

// ── parse the .proto into message/enum tables ───────────────────────────────
const messages = new Map();
const enums = new Map();
{
  const re = /^(message|enum)\s+(\w+)\s*\{/gm;
  let m;
  while ((m = re.exec(proto))) {
    const [, kind, name] = m;
    let depth = 1;
    let i = re.lastIndex;
    while (i < proto.length && depth > 0) {
      if (proto[i] === "{") depth++;
      else if (proto[i] === "}") depth--;
      i++;
    }
    const body = proto.slice(re.lastIndex, i - 1);
    if (kind === "message") messages.set(name, body);
    else enums.set(name, body);
  }
}

function oneofsOf(body) {
  const map = new Map();
  const re = /oneof\s+(\w+)\s*\{([^}]*)\}/g;
  let m;
  while ((m = re.exec(body))) {
    for (const line of m[2].split("\n")) {
      const f = /^\s*(repeated\s+)?([\w.]+)\s+(\w+)\s*=\s*(\d+);/.exec(line);
      if (f) map.set(f[3], m[1]);
    }
  }
  return map;
}

function fieldsOf(body) {
  const out = [];
  const oneofOf = oneofsOf(body);
  const stripped = body.replace(/oneof\s+\w+\s*\{[^}]*\}/g, "");
  const re = /^\s*(?:(repeated)\s+)?([\w.]+)\s+(\w+)\s*=\s*(\d+);/gm;
  let m;
  while ((m = re.exec(stripped))) {
    const [, repeated, type, name, no] = m;
    out.push({ no: Number(no), name, type, repeated: !!repeated, oneof: oneofOf.get(name) });
    oneofOf.delete(name);
  }
  for (const [name, oneof] of oneofOf) {
    const re2 = new RegExp(`^\\s*(repeated\\s+)?([\\w.]+)\\s+${name}\\s*=\\s*(\\d+);`, "m");
    const f = re2.exec(body);
    if (f) out.push({ no: Number(f[3]), name, type: f[2], repeated: !!f[1], oneof });
  }
  return out.sort((a, b) => a.no - b.no);
}

function mdMessage(name, anchorOf) {
  const body = messages.get(name);
  if (!body) return `\`${name}\` — _(not found)_`;
  const fields = fieldsOf(body);
  if (!fields.length) return `**\`${name}\`** — empty message\n`;
  const rows = fields
    .map((f) => {
      const t = f.repeated ? `repeated ${linkify(f.type, anchorOf)}` : linkify(f.type, anchorOf);
      return `| ${f.no} | \`${f.name}\` | ${t} | ${f.oneof ? `\`${f.oneof}\`` : ""} |`;
    })
    .join("\n");
  return `**\`${name}\`**\n\n| # | field | type | oneof |\n|---|---|---|---|\n${rows}\n`;
}

function linkify(type, anchorOf) {
  if (messages.has(type)) return `[\`${type}\`](#${anchorOf(type)})`;
  if (enums.has(type)) return `[\`${type}\`](#${anchorOf(type)})`;
  return `\`${type}\``;
}

// GitHub auto-anchors headings as the lowercased title with punctuation stripped.
const anchor = (n) => n.toLowerCase();
const enumAnchor = (n) => n.toLowerCase();
function anchorOf(n) {
  return messages.has(n) ? anchor(n) : enumAnchor(n);
}

// ── emit ────────────────────────────────────────────────────────────────────
let out = `# AnkiWeb API reference

> Auto-generated from \`proto/ankiweb.proto\` by \`npm run docs\`. Protocol notes and
> the reverse-engineering story live in [\`../README.md\`](../README.md).

Every endpoint listed below is a **\`POST\`** to \`https://<host>/svc/<group>/<action>\`
with \`Content-Type: application/octet-stream\` and a protobuf-encoded request body;
the response body is protobuf of the matching \`…Response\` type.

Rows marked **GET** take query-string parameters instead of a body.

\`\`\`
ankiweb.net    account · decks · search · shared · radmin
ankiuser.net   study · editor
\`\`\`

The two hosts issue **different** session cookies. Sending an \`ankiweb.net\` cookie to
\`ankiuser.net\` returns \`404\`, not \`403\` — an easy trap.

## Endpoints

| host | path | request | response | notes |
|---|---|---|---|---|
`;

for (const [group, action, base, note] of ENDPOINTS) {
  const host = ["study", "editor"].includes(group) ? "ankiuser" : "ankiweb";
  const isGet = ["list-decks", "list-addons", "item-info"].includes(action) && group === "shared";
  const method = isGet ? "GET " : "POST";
  const hasReq = messages.has(base + "Request");
  const reqCell = hasReq ? `[\`${base}Request\`](#${anchor(base + "Request")})` : "— _(query params)_";
  out += `| ${host} | \`${method} /svc/${group}/${action}\` | ${reqCell} | [\`${base}Response\`](#${anchor(base + "Response")}) | ${note} |\n`;
}

out += `
## Core messages

`;
for (const name of [
  "DeckTreeNode",
  "DecksDeckListInfoResponse",
  "SearchResponse",
  "SearchNote",
  "StudyCardsResponse",
  "QueuedCard",
  "CardAnswer",
  "NextStates",
  "SchedulingState",
  "EditorGetNoteInfoResponse",
  "EditorAddOrUpdateRequest",
  "EditorGetInfoForAddingResponse",
]) {
  out += `### ${name}\n\n${mdMessage(name, anchorOf)}\n`;
}

out += `## All message types

<details>
<summary>${messages.size} messages, ${enums.size} enums — expand</summary>

`;
for (const [name, body] of messages) {
  out += `### ${name}\n\n<a id="${anchor(name)}"></a>\n${mdMessage(name, anchorOf)}\n`;
}
out += `</details>\n\n## Enums\n\n`;
for (const [name, body] of enums) {
  const values = [...body.matchAll(/^\s*(\w+)\s*=\s*(\d+);/gm)].map((m) => `| ${m[2]} | \`${m[1]}\` |`).join("\n");
  out += `### ${name}\n\n<a id="${enumAnchor(name)}"></a>\n\n| # | value |\n|---|---|\n${values}\n\n`;
}

out += `## Notes & gotchas

* **\`403\`** means *no/expired cookie for this host*. \`404\` almost always means *wrong host*.
* On successful sign-in, \`POST https://ankiweb.net/svc/account/login\` returns a token.
  URL-encode it as the \`t\` query parameter and start the navigation with
  \`GET https://ankiuser.net/account/ankiuser-login?t=<token>\`, not on \`ankiweb.net\`.
  Follow the server's redirects and keep each session cookie scoped to its issuing host.
* \`study-cards\` is stateful. Request \`{}\` and keep the first card as current and the
  second (if any) as the prefetched next card. An empty initial queue has nothing to rate.
* When rating the current card, send its \`nextStates.current\` and the matching
  \`again\`, \`hard\`, \`good\`, or \`easy\` state (buttons 1–4). Set \`nextCardId\` to the
  prefetched card's id, or omit it if there is no prefetched card. The web reviewer
  promotes the **cached card object**: its faces, button labels and scheduling states
  come from that object, not the rating reply.
* The reply updates the counts and replenishes the prefetch slot. Use the second reply
  card if the first echoes the promoted id, otherwise use the first. If that slot
  is empty, there is no follower; a promoted card is still current. With no card to
  promote, the web reviewer goes to the finished page and still submits the last rating.
* Wait for the previous rating request before submitting the next. If a rating's
  outcome is uncertain, reopen the queue instead of replaying the write: a missing
  or unusable reply does not prove the server rejected it.
* Deck and shared-item ids are **snowflake-ish int64s** ( \`1.7e12\`), not small ints —
  keep them as \`bigint\` in JS.
* Shared-library listing endpoints are GET with query params (\`search\`, \`sort\`), and
  \`item-info\` takes \`sharedId\`. Missing params produce a plain-text 400 like
  \`Failed to deserialize query string: missing field \\\`sharedId\\\`\`.
`;

mkdirSync(path.join(root, "docs"), { recursive: true });
writeFileSync(path.join(root, "docs/API.md"), out);
console.log(`wrote docs/API.md (${messages.size} messages, ${enums.size} enums, ${ENDPOINTS.length} endpoints)`);
