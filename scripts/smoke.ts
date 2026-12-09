/**
 * Offline smoke test: decodes the recorded AnkiWeb responses in ./fixtures
 * with the generated schema and asserts the fields we care about.
 *
 * Run: npm test  (no network / no cookies needed)
 */
import { readFileSync } from "node:fs";
import path from "node:path";
import { fromBinary } from "@bufbuild/protobuf";
import { pb } from "../src/client.js";

const dir = path.join(process.cwd(), "fixtures");
const read = (f: string) => new Uint8Array(readFileSync(path.join(dir, f)));

let failures = 0;
function check(name: string, cond: boolean, detail = "") {
  console.log(`${cond ? "✓" : "✗"} ${name}${detail ? ` — ${detail}` : ""}`);
  if (!cond) failures++;
}

// ── deck list ────────────────────────────────────────────────────────────────
const decks = fromBinary(pb.DecksDeckListInfoResponseSchema, read("deck-list-info.bin"));
const root = decks.topNode!;
check("deck-list: root has children", root.children.length >= 2, `${root.children.length} top decks`);
check("deck-list: nested deck named 'Genki 1'", root.children.some((c) => c.name === "Genki 1"));
check("deck-list: current_deck_id set", decks.currentDeckId > 0n, String(decks.currentDeckId));
check("deck-list: collection size", Number(decks.collectionSizeBytes) > 0, `${decks.collectionSizeBytes} bytes`);

const g = root.children.find((c) => c.name === "Genki 1")!;
check("deck-list: 3 levels deep", g.children[0]!.children[0]!.level === 3);
check("deck-list: due counts on leaf", g.children[0]!.children[0]!.reviewCount > 0);

// ── study cards ──────────────────────────────────────────────────────────────
const study = fromBinary(pb.StudyCardsResponseSchema, read("study-cards.bin"));
check("study: sched_ver 3", study.schedVer === 3);
check("study: has queued cards", study.cards.length > 0, `${study.cards.length} cards`);
const card = study.cards[0]!;
check("study: card has question html", card.question.length > 50);
check("study: card has 4 answer buttons", card.buttonLabels.length === 4, card.buttonLabels.join(" | "));
check("study: next_states has current", card.nextStates?.current != null);
check("study: 'again' is a learning state", card.nextStates!.again?.kind.value?.kind.case === "learning");
check("study: 'easy' is a review state", card.nextStates!.easy?.kind.value?.kind.case === "review");

// ── search ───────────────────────────────────────────────────────────────────
const search = fromBinary(pb.SearchResponseSchema, read("search.bin"));
check("search: notes returned", search.notes.length > 0, `${search.notes.length} notes`);
check("search: joined fields populated", (search.notes[0]?.joinedFields.length ?? 0) > 10);

// ── addon listing (big payload) ─────────────────────────────────────────────
const addons = fromBinary(pb.AddonListResponseSchema, read("list-addons.bin"));
check("addons: listing rows", addons.rows.length > 100, `${addons.rows.length} addons`);
check("addons: rows carry ratings", (addons.rows[0]?.thumbsUp ?? 0) > 0);
check(
  "addons: upload status enum decoded",
  addons.userUploadStatus === pb.UserUploadStatus.CAN_UPLOAD,
  pb.UserUploadStatus[addons.userUploadStatus],
);
check("addons: rows expose max_supported_version", (addons.rows[0]?.maxSupportedVersion ?? 0) > 0, String(addons.rows[0]?.maxSupportedVersion));

// ── shared deck listing ─────────────────────────────────────────────────────
const deckRows = fromBinary(pb.SharedDeckListResponseSchema, read("list-decks-genki.bin"));
check("shared decks: rows returned", deckRows.rows.length > 0, `${deckRows.rows.length} decks`);
check("shared decks: rows expose note/audio/image counts", (deckRows.rows[0]?.notes ?? 0) > 0, `${deckRows.rows[0]?.notes} notes`);
check("shared decks: first row is a Genki deck", /genki/i.test(deckRows.rows[0]?.title ?? ""));

// ── routing + cookie jar (offline) ──────────────────────────────────────────
const { failures: routingFailures } = await import("./routing.test.js");
failures += routingFailures;

console.log(`\n${failures === 0 ? "All checks passed" : `${failures} check(s) failed`}`);
process.exit(failures === 0 ? 0 : 1);
