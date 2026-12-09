/**
 * Offline tests for host routing and the cookie jar — the two things that
 * silently turn into 404s when they are wrong.
 *
 * Run: npm test  (scripts/smoke.ts runs these too)
 */
import assert from "node:assert/strict";
import { AnkiWeb } from "../src/client.js";
import { CookieJar } from "../src/cookies.js";

let failures = 0;
function test(name: string, fn: () => void) {
  try {
    fn();
    console.log(`✓ ${name}`);
  } catch (e) {
    failures++;
    console.log(`✗ ${name}\n   ${(e as Error).message}`);
  }
}

test("routing: decks → ankiweb.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/decks/deck-list-info"), "https://ankiweb.net/svc/decks/deck-list-info");
});

test("routing: search → ankiweb.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/search/search"), "https://ankiweb.net/svc/search/search");
});

test("routing: study → ankiuser.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/study/study-cards"), "https://ankiuser.net/svc/study/study-cards");
});

test("routing: editor → ankiuser.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/editor/add-or-update"), "https://ankiuser.net/svc/editor/add-or-update");
});

test("routing: custom hosts are honoured", () => {
  const c = new AnkiWeb({ baseUrl: "https://web.example/", studyUrl: "https://user.example" });
  assert.equal(c.urlFor("/svc/decks/deck-list-info"), "https://web.example/svc/decks/deck-list-info");
  assert.equal(c.urlFor("/svc/study/study-cards"), "https://user.example/svc/study/study-cards");
});

test("cookies: one header is applied to both hosts", () => {
  const c = new AnkiWeb({ cookie: "ankiweb=AAA; has_auth=1" });
  assert.equal(c.cookies.header("ankiweb.net"), "ankiweb=AAA; has_auth=1");
  assert.equal(c.cookies.header("ankiuser.net"), "ankiweb=AAA; has_auth=1");
});

test("cookies: per-host values stay separate", () => {
  const c = new AnkiWeb({ cookies: { "ankiweb.net": "ankiweb=WEB", "ankiuser.net": "ankiweb=USER" } });
  assert.equal(c.cookies.header("ankiweb.net"), "ankiweb=WEB");
  assert.equal(c.cookies.header("ankiuser.net"), "ankiweb=USER");
});

test("cookies: a host without cookies yields undefined", () => {
  const c = new AnkiWeb({ cookies: { "ankiweb.net": "ankiweb=WEB" } });
  assert.equal(c.cookies.header("ankiuser.net"), undefined);
});

test("cookies: Set-Cookie replaces and deletes", () => {
  const jar = CookieJar.fromHeader("ankiweb=old; has_auth=1", ["ankiweb.net"]);
  jar.setFromSetCookie("ankiweb.net", ["ankiweb=new; Path=/; HttpOnly; Secure"]);
  assert.equal(jar.get("ankiweb.net", "ankiweb"), "new");
  jar.setFromSetCookie("ankiweb.net", ["has_auth=; Max-Age=0; Path=/"]);
  assert.equal(jar.get("ankiweb.net", "has_auth"), undefined);
  assert.equal(jar.header("ankiweb.net"), "ankiweb=new");
});

test("cookies: values containing '=' survive", () => {
  const jar = CookieJar.fromHeader("ankiweb=a.b.c==; has_auth=1", ["ankiweb.net"]);
  assert.equal(jar.get("ankiweb.net", "ankiweb"), "a.b.c==");
});

test("cookies: round-trips through session()", () => {
  const c = new AnkiWeb({ cookies: { "ankiweb.net": "ankiweb=WEB", "ankiuser.net": "ankiweb=USER" } });
  const again = new AnkiWeb({ cookies: c.session() });
  assert.equal(again.cookies.header("ankiuser.net"), "ankiweb=USER");
});

export { failures };
