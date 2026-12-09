#!/usr/bin/env node
/**
 * ikna — small CLI over the unofficial AnkiWeb client.
 *
 * Auth, in order of preference:
 *   1. ANKIWEB_COOKIE env var (raw Cookie header, applied to both hosts)
 *   2. ./.ankiweb-cookie  (same format, or: a JSON object keyed by host)
 *   3. --browser <name> / ANKIWEB_BROWSER — read cookies from a local browser
 */
import { AnkiWeb, AnkiWebError, pb } from "./client.js";
import { importCookies, type BrowserName } from "./browser-cookies.js";
import { existsSync, readFileSync } from "node:fs";
import path from "node:path";

const COOKIE_FILE = path.join(process.cwd(), ".ankiweb-cookie");

function sessionFromEnvOrFile(): Record<string, string> | undefined {
  const raw = process.env.ANKIWEB_COOKIE ?? (existsSync(COOKIE_FILE) ? readFileSync(COOKIE_FILE, "utf8").trim() : undefined);
  if (!raw) return undefined;
  if (raw.startsWith("{")) {
    try {
      return JSON.parse(raw) as Record<string, string>;
    } catch {
      /* fall through: treat as a raw header */
    }
  }
  return { "ankiweb.net": raw, "ankiuser.net": raw };
}

function makeClient(browser?: BrowserName) {
  const environment = browser ?? (process.env.ANKIWEB_BROWSER as BrowserName | undefined);
  const cookies = sessionFromEnvOrFile() ?? (environment ? importCookies({ browser: environment }) : undefined);
  const client = new AnkiWeb({
    cookies,
    baseUrl: process.env.ANKIWEB_HOST,
    studyUrl: process.env.ANKIUSER_HOST,
  });
  if (!client.hasSession()) {
    console.error(
      "No session cookie found.\n" +
        "  • Log in to ankiweb.net in Brave (or Chrome) and run: ikna --browser brave <command>\n" +
        "  • or set ANKIWEB_COOKIE='ankiweb=…; has_auth=1' (copy the Cookie header from DevTools)\n" +
        "  • or write it to ./.ankiweb-cookie",
    );
    process.exit(1);
  }
  return client;
}

const fmt = (n: number | bigint) => Number(n).toLocaleString("en-US");

function stripHtml(s: string): string {
  return s
    .replace(/<(style|script)\b[^>]*>[\s\S]*?<\/\1>/gi, " ")
    .replace(/\[sound:([^\]]+)\]/gi, "🔊$1")
    .replace(/<br\s*\/?>/gi, " ")
    .replace(/<[^>]+>/g, " ")
    .replace(/&nbsp;/g, " ")
    .replace(/&lt;/g, "<")
    .replace(/&gt;/g, ">")
    .replace(/&amp;/g, "&")
    .replace(/\s+/g, " ")
    .trim();
}

function printTree(node: pb.DeckTreeNode, depth = 0) {
  const name = node.name || "(all decks)";
  console.log(
    `${"  ".repeat(depth)}${name.padEnd(Math.max(0, 46 - depth * 2))}` +
      `new ${String(node.newCount).padStart(5)}  learn ${String(node.learnCount).padStart(4)}  ` +
      `due ${String(node.reviewCount).padStart(5)}` +
      (node.totalIncludingChildren ? `  of ${fmt(node.totalIncludingChildren)}` : "") +
      (node.filtered ? "  [filtered]" : "") +
      (node.collapsed ? "  [collapsed]" : ""),
  );
  for (const c of node.children) printTree(c, depth + 1);
}

function stateLabel(s: pb.SchedulingState | undefined): string {
  if (!s || s.kind.case === undefined) return "";
  if (s.kind.case === "filtered") {
    const f = s.kind.value?.kind;
    if (f?.case === "preview") return `preview ${f.value?.scheduledSecs ?? "?"}s`;
    if (f?.case === "rescheduling") return `reschedule from ${normalLabel(f.value?.originalState)}`;
    return "filtered";
  }
  return normalLabel(s.kind.value);
}

function normalLabel(n: pb.SchedulingStateNormal | undefined): string {
  const norm = n?.kind;
  switch (norm?.case) {
    case "new":
      return `new #${norm.value?.position ?? "?"}`;
    case "learning":
      return `learn ${norm.value?.scheduledSecs ?? "?"}s`;
    case "review":
      return `review ${norm.value?.scheduledDays ?? "?"}d`;
    case "relearning":
      return `relearn ${norm.value?.learning?.scheduledSecs ?? "?"}s`;
    default:
      return "normal";
  }
}

function usage() {
  console.log(`ikna — unofficial AnkiWeb client

Usage:
  ikna [--browser brave|chrome|edge|chromium|arc] <command> [args]

Account
  status                      Check that the session cookie works
  whoami                      Account email + sizes (settings, media)

Decks
  decks                       Deck tree with new / learn / due counts
  decks add <name>            Create a deck (nested with ::)
  decks rename <id> <name>    Rename a deck
  decks rm <id>               Delete a deck
  decks select <id>           Make <id> the deck new cards go into
  limits                      Daily new/review limits for the current deck

Notes
  search <query>              Anki search syntax, e.g. 'deck:Genki* -is:suspended'
  note <note_id>              Show a note's fields and tags

Study
  study [--limit N]           Show the next due cards and their buttons
  study --answer <btn> [--card <id>] [--dry-run]
                              Answer the current card (1=again 2=hard 3=good 4=easy)

Shared library
  shared decks <query>        Search shared decks
  shared addons <query>       Search shared add-ons
  shared item <shared_id>     Show a shared deck/add-on page (description, reviews)
  shared mine                 Your shared items and reviews

Auth
  ANKIWEB_COOKIE='ankiweb=…; has_auth=1'   raw Cookie header, both hosts
  ./.ankiweb-cookie                        same value, or {"ankiweb.net":"…","ankiuser.net":"…"}
  --browser <name>                         import cookies from a local browser (macOS)
`);
}

async function main() {
  const argv = process.argv.slice(2);
  let browser: BrowserName | undefined;
  const rest: string[] = [];
  for (let i = 0; i < argv.length; i++) {
    if (argv[i] === "--browser") browser = argv[++i] as BrowserName;
    else rest.push(argv[i]!);
  }
  const [cmd, sub, ...args] = rest;

  if (!cmd || cmd === "help" || cmd === "--help" || cmd === "-h") {
    usage();
    return;
  }

  const client = makeClient(browser);

  try {
    switch (cmd) {
      case "status": {
        const r = await client.accountStatus();
        console.log(r.loggedIn ? "✓ logged in" : `✗ not logged in${r.redirectTo ? ` (→ ${r.redirectTo})` : ""}`);
        break;
      }

      case "whoami": {
        const [settings, media, decks] = await Promise.all([client.getSettings(), client.totalMedia(), client.deckListInfo()]);
        console.log(`email     ${settings.currentEmail}`);
        console.log(`collection ${(Number(decks.collectionSizeBytes) / 1e6).toFixed(1)} MB`);
        console.log(`media      ${(Number(media.totalBytes) / 1e6).toFixed(1)} MB`);
        break;
      }

      case "decks": {
        if (sub === "add") {
          await client.createDeck(args.join(" "));
          console.log("deck created");
        } else if (sub === "rename") {
          await client.renameDeck(BigInt(args[0]!), args.slice(1).join(" "));
          console.log("renamed");
        } else if (sub === "rm" || sub === "remove") {
          await client.removeDeck(BigInt(args[0]!));
          console.log("removed");
        } else if (sub === "select") {
          await client.selectDeck(BigInt(args[0]!));
          console.log("selected");
        } else {
          const r = await client.deckListInfo();
          if (!r.topNode) throw new Error("No deck tree returned");
          printTree(r.topNode);
          console.log(
            `\ncurrent deck ${r.currentDeckId} · collection ${(Number(r.collectionSizeBytes) / 1e6).toFixed(1)} MB · ` +
              `media ${(Number(r.mediaSizeBytes) / 1e6).toFixed(1)} MB`,
          );
        }
        break;
      }

      case "limits": {
        const r = await client.deckLimits();
        if (r.error) console.error("error:", r.error);
        console.log(`new ${r.new}  review ${r.review}  (new cards ignore review limit: ${r.newCardsIgnoreReviewLimit})`);
        break;
      }

      case "search": {
        const q = [sub, ...args].filter(Boolean).join(" ");
        if (!q) throw new Error("Usage: ikna search <query>");
        const r = await client.search(q);
        if (r.error) console.error("error:", r.error);
        for (const n of r.notes) {
          console.log(`#${n.noteId}  ${stripHtml(n.joinedFields.split(" / ").filter(Boolean).slice(0, 3).join(" · ")).slice(0, 140)}`);
        }
        console.log(`\n${r.notes.length} note(s)${r.notes.length >= 100 ? " (capped at 100)" : ""}`);
        break;
      }

      case "note": {
        if (!sub) throw new Error("Usage: ikna note <note_id>");
        const r = await client.noteInfo(BigInt(sub));
        r.notetypeFields.forEach((f, i) => console.log(`${f.name.padEnd(18)} ${stripHtml(r.fields[i] ?? "").slice(0, 200)}`));
        console.log(`tags: ${r.tags || "(none)"}`);
        break;
      }

      case "study": {
        const limit = numFlag(rest, "--limit") ?? 20;
        const answer = numFlag(rest, "--answer");
        const cardId = numFlag(rest, "--card");
        const dryRun = rest.includes("--dry-run");

        const r = await client.studyCards();
        console.log(`sched v${r.schedVer} · new ${r.newCount}  learn ${r.learnCount}  review ${r.reviewCount}\n`);

        if (answer !== undefined) {
          const card = r.cards.find((c) => c.cardId === BigInt(cardId ?? r.cards[0]?.cardId ?? 0)) ?? r.cards[0];
          if (!card) throw new Error("No card to answer");
          const next = [undefined, card.nextStates?.again, card.nextStates?.hard, card.nextStates?.good, card.nextStates?.easy][answer];
          if (!next) throw new Error(`Button ${answer} is not valid for this card (has ${card.buttonLabels.length})`);
          // The server tracks which card you were shown; tell it which one you are *not* answering.
          const other = r.cards.find((c) => c.cardId !== card.cardId);
          console.log(`answering card ${card.cardId} → ${card.buttonLabels[answer - 1] ?? answer} (${stateLabel(next)})`);
          if (!dryRun) {
            const after = await client.answerCard({
              cardId: card.cardId,
              answerButton: answer,
              currentState: card.nextStates?.current,
              nextState: next,
              nextCardId: other?.cardId,
            });
            console.log(`\n✓ saved · next batch has ${after.cards.length} card(s)`);
          }
          break;
        }

        for (const c of r.cards.slice(0, limit)) {
          console.log(`── card ${c.cardId}  note ${c.noteId}  [${c.buttonLabels.map((b, i) => `${i + 1}:${b}`).join("  ")}]`);
          console.log(`   Q ${stripHtml(c.question).slice(0, 220)}`);
          if (c.answer) console.log(`   A ${stripHtml(c.answer).slice(0, 220)}`);
          console.log(`   current: ${stateLabel(c.nextStates?.current)}`);
          console.log();
        }
        break;
      }

      case "shared": {
        if (sub === "decks") {
          const r = await client.listSharedDecks({ search: args.join(" ") });
          for (const d of r.rows) {
            console.log(`${String(d.id).padStart(10)}  ${d.title.slice(0, 60).padEnd(60)} 👍${d.thumbsUp}  ${fmt(d.notes)} notes`);
          }
          console.log(`\n${r.rows.length} deck(s)`);
        } else if (sub === "addons") {
          const r = await client.listSharedAddons({ search: args.join(" ") });
          for (const a of r.rows) {
            console.log(`${String(a.id).padStart(10)}  ${a.title.slice(0, 60).padEnd(60)} 👍${a.thumbsUp}  ≤${a.maxSupportedVersion}`);
          }
          console.log(`\n${r.rows.length} add-on(s)`);
        } else if (sub === "item") {
          const id = Number(args[0] ?? sub);
          const r = await client.sharedItemInfo(id);
          if (r.kind.case !== "available") {
            console.log(r.kind.case === "missing" ? "item not found" : "access denied");
            break;
          }
          const it = r.kind.value!;
          console.log(`${it.title}  (${it.kind.case ?? "?"})`);
          console.log(`👍 ${it.thumbsUp}  👎 ${it.thumbsDown}  size ${(it.size / 1e6).toFixed(2)} MB  updated ${new Date(Number(it.lastUpdated) * 1000).toISOString().slice(0, 10)}`);
          if (it.tags.trim()) console.log(`tags: ${it.tags.trim().replace(/\s+/g, " ")}`);
          console.log();
          console.log(stripHtml(it.description).slice(0, 1200));
          if (it.reviews.length) {
            console.log(`\n${it.reviews.length} review(s) · showing 3`);
            for (const rv of it.reviews.slice(0, 3)) {
              const stars = rv.thumbsUp ? "👍" : "👎";
              const when = new Date(Number(rv.postTimestamp) * 1000).toISOString().slice(0, 10);
              console.log(`  ${stars}  ${when}  ${stripHtml(rv.body ?? "").slice(0, 160)}`);
            }
          }
        } else if (sub === "mine") {
          const r = await client.listMine();
          for (const i of r.items) console.log(`${i.id}  ${i.title}  👍${i.thumbsUp}`);
          for (const rv of r.reviews) console.log(`review on ${rv.itemId}: ${stripHtml(rv.review?.body ?? "")}`);
          if (!r.items.length && !r.reviews.length) console.log("nothing shared yet");
        } else {
          usage();
          process.exitCode = 1;
        }
        break;
      }

      default:
        usage();
        process.exitCode = 1;
    }
  } catch (e) {
    if (e instanceof AnkiWebError && e.status === 403) {
      console.error("✗ 403 — the cookie is stale. Log in again and re-run with fresh cookies (or --browser brave).");
      process.exitCode = 1;
    } else {
      throw e;
    }
  }
}

function numFlag(argv: string[], flag: string): number | undefined {
  const i = argv.indexOf(flag);
  if (i < 0) return undefined;
  return Number(argv[i + 1]);
}

main().catch((e) => {
  console.error(e instanceof Error ? e.message : e);
  process.exitCode = 1;
});
