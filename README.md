# ikna — an unofficial AnkiWeb client

Anki's docs describe a local [AnkiConnect](https://foosoft.net/projects/anki-connect/) API and the
`sync` protocol — neither is useful for a *web* client. But `ankiweb.net` itself is a clean,
typed API; it is just **protobuf over POST** with no published schema.

This repo contains the schema recovered from the frontend bundle, a typed TypeScript client and a
small CLI, so you can build a web/mobile/desktop Anki client without guessing bytes.

```
The relevant part of the API, in one picture:

  POST https://ankiweb.net/svc/decks/deck-list-info
  Content-Type: application/octet-stream
  Body: protobuf DecksDeckListInfoRequest { minutes_west_of_utc }
  Reply: protobuf DecksDeckListInfoResponse { top_node, current_deck_id, … }
```

---

## TL;DR

```bash
npm install
npx tsx src/cli.ts --browser brave decks      # your deck tree
npx tsx src/cli.ts --browser brave study      # next due cards
```

```ts
import { AnkiWeb } from "./src/client.js";
import { importCookies } from "./src/browser-cookies.js";

const anki = new AnkiWeb({ cookies: importCookies({ browser: "brave" }) });

const { topNode } = await anki.deckListInfo();
for (const deck of topNode!.children) {
  console.log(deck.name, deck.newCount, deck.learnCount, deck.reviewCount);
}

const cards = await anki.studyCards();
console.log(cards.cards[0].question, cards.cards[0].buttonLabels); // ["<1m","<6m","<10m","5d"]
```

---

## How the API was found

1. Open `https://ankiweb.net/decks` and watch the Network tab: every call is
   `POST /svc/<group>/<action>` with `Content-Type: application/octet-stream` and a **binary** body.
   Binary is why the API "isn't readable" — it is protobuf.
2. The frontend is a SvelteKit app. The whole protobuf schema is embedded in
   `/_app/immutable/chunks/frontend.CGtXrk30.mjs` as [protobuf-es](https://github.com/bufbuild/protobuf-es)
   `makeMessageType(...)` / `makeEnum(...)` calls — field numbers, names, kinds and oneofs included,
   plus the full endpoint list. `scripts/gen-docs.mjs` and [`docs/API.md`](docs/API.md) are generated
   from the recovered schema.
3. Recovered: **57 endpoints, 174 messages, 11 enums** → [`proto/ankiweb.proto`](proto/ankiweb.proto),
   turned into TypeScript by `protoc-gen-es` ([`src/proto/ankiweb_pb.ts`](src/proto/ankiweb_pb.ts)).
   [`docs/API.md`](docs/API.md) documents the 41 user-facing endpoints; the 16 `radmin/*`
   staff endpoints are typed too, just rarely useful (and gated by an admin flag).

## Protocol rules that matter

| rule | detail |
|---|---|
| **Host routing** | `ankiweb.net` serves `account · decks · search · shared · radmin`; `ankiuser.net` serves `study · editor`. |
| **Per-host cookies** | The two hosts issue **different** `ankiweb` JWTs (`c:1` vs `c:2`). A cookie from one host returns `404` on the other. |
| **Status codes** | `403` = no/expired cookie for *this* host. `404` = wrong host for this endpoint. |
| **Responses** | Raw protobuf, no envelope — decode with the matching `…Response` message. |
| **GET endpoints** | The shared-library browse endpoints take query params (`?search=`, `?sort=`, `?sharedId=`), everything else is POST with a body. |
| **Ids** | Deck / note / card ids are int64 around `1.7e12` — keep them as `bigint` in JS. |

## Authentication

AnkiWeb issues two HttpOnly cookies per host — `ankiweb` (a JWT) and `has_auth=1`.

The web app logs in in two steps, now implemented by `AnkiWeb.login()`:

```
POST /svc/account/login { username, password }   → { status: AUTHENTICATED, token }
GET  /account/ankiuser-login?t=<token>           → Set-Cookie on ankiweb.net and ankiuser.net
```

If you don't want to store the password, grab the cookies from the browser. Three options:

```bash
# 1. Straight out of Brave (macOS; reads the browser's cookie DB + Keychain key)
npx tsx src/cli.ts --browser brave decks
#    also: --browser chrome | edge | chromium | arc

# 2. Env var (copy the whole Cookie header from DevTools → Network → any /svc/ request)
export ANKIWEB_COOKIE='ankiweb=eyJ…; has_auth=1'

# 3. A file
echo 'ankiweb=eyJ…; has_auth=1' > .ankiweb-cookie     # or
echo '{"ankiweb.net":"ankiweb=…","ankiuser.net":"ankiweb=…"}' > .ankiweb-cookie
```

Because the session JWT is rotated by the browser, imported cookies eventually expire: when calls
start returning `403`, re-import. `ANKIWEB_HOST` / `ANKIUSER_HOST` override the two base URLs.

## Using the client

```ts
import { AnkiWeb, pb } from "./src/client.js";
import { importCookies } from "./src/browser-cookies.js";

const anki = new AnkiWeb({ cookies: importCookies({ browser: "brave" }) });

// Decks
const tree = await anki.deckListInfo();
await anki.createDeck("Japanese::Genki::L00");
await anki.renameDeck(deckId, "Genki::L00::Greetings");
await anki.selectDeck(deckId);
await anki.removeDeck(deckId);
const limits = await anki.deckLimits();

// Notes
const found = await anki.search("deck:Genki* -is:suspended");
const note = await anki.noteInfo(found.notes[0].noteId);
const addable = await anki.infoForAdding();              // notetypes, decks, fields
await anki.addOrUpdateNote({
  fields: ["front", "back"],
  tags: "from-ikna",
  mode: { case: "add", value: { notetypeId, deckId } },
});

// Study (automatically routed to ankiuser.net)
const batch = await anki.studyCards();
const card = batch.cards[0];
await anki.answerCard({
  cardId: card.cardId,
  answerButton: 3,                                        // 1=again 2=hard 3=good 4=easy
  currentState: card.nextStates?.current,
  nextState: card.nextStates?.good,
  nextCardId: batch.cards[1]?.cardId,
});

// Shared-deck library (GET + query params)
const decks = await anki.listSharedDecks({ search: "genki", sort: "rating" });
const page = await anki.sharedItemInfo(decks.rows[0].id);

// Escape hatch: any recovered endpoint, typed
const custom = await anki.rpc(
  "/svc/study/get-deck-limits",
  pb.StudyGetDeckLimitsRequestSchema,
  pb.StudyGetDeckLimitsResponseSchema,
);
```

`pb` re-exports every message, enum and schema, so any of the 57 endpoints can be called with
`anki.rpc(path, RequestSchema, ResponseSchema, body)` even if there is no convenience method.

## CLI

```
ikna [--browser brave] <command>

  status                     check the session
  whoami                     email + collection/media size
  decks                      deck tree with new / learn / due counts
  decks add <name>           create (use :: to nest)
  decks rename <id> <name>   rename
  decks rm <id>              delete
  decks select <id>          choose the deck new cards go into
  limits                     daily new/review limits
  search <query>             Anki search syntax
  note <note_id>             fields + tags of a note
  study [--limit N]          next due cards and answer buttons
  study --answer <1-4> [--dry-run]
                             answer the current card
  shared decks <query>       search shared decks
  shared addons <query>      search add-ons
  shared item <shared_id>    shared item page
  shared mine                your shared items and reviews
```

## Repository layout

```
proto/ankiweb.proto          recovered schema (174 messages, 11 enums, 57 rpcs)
src/proto/ankiweb_pb.ts      generated protobuf-es bindings
src/client.ts                AnkiWeb class: routing, cookie jar, typed methods
src/cookies.ts               per-host cookie jar
src/browser-cookies.ts       import cookies from Brave/Chrome/Edge/Chromium/Arc
src/cli.ts                   the ikna CLI
docs/API.md                  auto-generated endpoint + message reference
scripts/gen-docs.mjs         docs generator
scripts/smoke.ts             offline decoder tests over recorded responses
fixtures/*.bin               real captured responses (deck tree, cards, search, listings)
```

```bash
npm run docs      # regenerate docs/API.md from the proto
npm test          # offline decode checks against fixtures/
npm run build     # tsc → dist/
```

## Relationship to `hafez`

This is the data layer for [**hafez**](https://github.com/mohammadamin16/hafez), a React Native client for
Anki. AnkiWeb gives you a typed backend but no published contract, so the schema and transport live here.

## License & attribution

AGPL-3.0-or-later. The data model is derived from Anki's own protobuf definitions
([`ankitects/anki`](https://github.com/ankitects/anki) → `proto/anki/*.proto`), © Ankitects Pty Ltd and
contributors, AGPL-3.0. The HTTP transport (endpoint paths, host routing, session handling) was determined
by observing AnkiWeb and is documented here for interoperability. See [`LICENSE`](LICENSE) and
[`NOTICE`](NOTICE).

"Anki" and "AnkiWeb" are trademarks of Ankitects Pty Ltd. This project is unofficial and not affiliated
with or endorsed by Ankitects Pty Ltd.

## Caveats

* This is an **undocumented, internal API**: AnkiWeb can change it without notice. The frontend
  bundle is the source of truth — re-extract if something breaks.
* Fields are reverse-engineered from names in the bundle; a few message names were inferred
  (e.g. `AddonInfo2`) because the bundle had none.
* The client is not rate-limit aware. Be polite: the web app is a single-user session, so hammering
  the API affects the same account.
* `study-cards` is stateful server-side (it tracks the cards it showed you). Send answers with the
  `nextCardId` of the *other* card from the batch so the session stays in sync.
* Not affiliated with Anki.
