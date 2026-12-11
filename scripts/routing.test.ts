/**
 * Offline tests for host routing and the cookie jar — the two things that
 * silently turn into 404s when they are wrong.
 *
 * Run: npm test  (scripts/smoke.ts runs these too)
 */
import assert from "node:assert/strict";
import { create, toBinary } from "@bufbuild/protobuf";
import { AnkiWeb, AnkiWebError, pb } from "../src/client.js";
import { CookieJar } from "../src/cookies.js";

let failures = 0;
async function test(name: string, fn: () => void | Promise<void>) {
  try {
    await fn();
    console.log(`✓ ${name}`);
  } catch (e) {
    failures++;
    console.log(`✗ ${name}\n   ${(e as Error).message}`);
  }
}

await test("routing: decks → ankiweb.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/decks/deck-list-info"), "https://ankiweb.net/svc/decks/deck-list-info");
});

await test("routing: search → ankiweb.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/search/search"), "https://ankiweb.net/svc/search/search");
});

await test("routing: study → ankiuser.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/study/study-cards"), "https://ankiuser.net/svc/study/study-cards");
});

await test("routing: editor → ankiuser.net", () => {
  const c = new AnkiWeb();
  assert.equal(c.urlFor("/svc/editor/add-or-update"), "https://ankiuser.net/svc/editor/add-or-update");
});

await test("routing: custom hosts are honoured", () => {
  const c = new AnkiWeb({ baseUrl: "https://web.example/", studyUrl: "https://user.example" });
  assert.equal(c.urlFor("/svc/decks/deck-list-info"), "https://web.example/svc/decks/deck-list-info");
  assert.equal(c.urlFor("/svc/study/study-cards"), "https://user.example/svc/study/study-cards");
});

await test("cookies: one header is applied to both hosts", () => {
  const c = new AnkiWeb({ cookie: "ankiweb=AAA; has_auth=1" });
  assert.equal(c.cookies.header("ankiweb.net"), "ankiweb=AAA; has_auth=1");
  assert.equal(c.cookies.header("ankiuser.net"), "ankiweb=AAA; has_auth=1");
});

await test("cookies: per-host values stay separate", () => {
  const c = new AnkiWeb({ cookies: { "ankiweb.net": "ankiweb=WEB", "ankiuser.net": "ankiweb=USER" } });
  assert.equal(c.cookies.header("ankiweb.net"), "ankiweb=WEB");
  assert.equal(c.cookies.header("ankiuser.net"), "ankiweb=USER");
});

await test("cookies: a host without cookies yields undefined", () => {
  const c = new AnkiWeb({ cookies: { "ankiweb.net": "ankiweb=WEB" } });
  assert.equal(c.cookies.header("ankiuser.net"), undefined);
});

await test("cookies: Set-Cookie replaces and deletes", () => {
  const jar = CookieJar.fromHeader("ankiweb=old; has_auth=1", ["ankiweb.net"]);
  jar.setFromSetCookie("ankiweb.net", ["ankiweb=new; Path=/; HttpOnly; Secure"]);
  assert.equal(jar.get("ankiweb.net", "ankiweb"), "new");
  jar.setFromSetCookie("ankiweb.net", ["has_auth=; Max-Age=0; Path=/"]);
  assert.equal(jar.get("ankiweb.net", "has_auth"), undefined);
  assert.equal(jar.header("ankiweb.net"), "ankiweb=new");
});

await test("cookies: values containing '=' survive", () => {
  const jar = CookieJar.fromHeader("ankiweb=a.b.c==; has_auth=1", ["ankiweb.net"]);
  assert.equal(jar.get("ankiweb.net", "ankiweb"), "a.b.c==");
});

await test("cookies: round-trips through session()", () => {
  const c = new AnkiWeb({ cookies: { "ankiweb.net": "ankiweb=WEB", "ankiuser.net": "ankiweb=USER" } });
  const again = new AnkiWeb({ cookies: c.session() });
  assert.equal(again.cookies.header("ankiuser.net"), "ankiweb=USER");
});

const webUrl = "https://web.example:8443";
const studyUrl = "https://study.example:9443";
const fakeToken = "fake token+&?";
const fakeCookie = "ankiweb=fake-study-cookie";
const privateQuery = "private=fake-query-value";

await test("login posts to web, starts the handoff on study, and keeps cookies per host", async () => {
  const body = toBinary(pb.AccountLoginResponseSchema, create(pb.AccountLoginResponseSchema, {
    status: pb.LoginResponseStatus.AUTHENTICATED,
    token: fakeToken,
  }));
  const responses = [
    new Response(body, { headers: { "Set-Cookie": "ankiweb=fake-web-cookie; Path=/; HttpOnly" } }),
    new Response(null, {
      status: 302,
      headers: { Location: "/account/next", "Set-Cookie": `${fakeCookie}; Path=/; HttpOnly` },
    }),
    new Response(null, { status: 303, headers: { Location: `${webUrl}/decks` } }),
    new Response(null, { status: 204, headers: { "Set-Cookie": "ankiweb=final-web-cookie; Path=/" } }),
  ];
  const requests: unknown[] = [];
  const client = new AnkiWeb({
    baseUrl: webUrl,
    studyUrl: `${studyUrl}/`,
    fetch: async (input, init) => {
      requests.push([String(input), init?.method, new Headers(init?.headers).get("cookie"), init?.redirect]);
      return responses.shift() ?? new Response(null, { status: 500 });
    },
  });

  const result = await client.login("fake-user", "fake-password");
  assert.equal(result.status, pb.LoginResponseStatus.AUTHENTICATED);
  assert.deepEqual(requests, [
    [`${webUrl}/svc/account/login`, "POST", null, undefined],
    [`${studyUrl}/account/ankiuser-login?t=${encodeURIComponent(fakeToken)}`, "GET", null, "manual"],
    [`${studyUrl}/account/next`, "GET", fakeCookie, "manual"],
    [`${webUrl}/decks`, "GET", "ankiweb=fake-web-cookie", "manual"],
  ]);
  assert.deepEqual(client.session(), {
    "web.example": "ankiweb=final-web-cookie",
    "study.example": fakeCookie,
  });
});

await test("login supports distinct configured HTTP ports on localhost", async () => {
  const web = "http://localhost:8000";
  const study = "http://localhost:8001";
  const calls: string[] = [];
  const client = new AnkiWeb({
    baseUrl: web,
    studyUrl: study,
    fetch: async (input, init) => {
      calls.push(String(input));
      if (init?.method === "POST") {
        return new Response(toBinary(pb.AccountLoginResponseSchema, create(pb.AccountLoginResponseSchema, {
          status: pb.LoginResponseStatus.AUTHENTICATED,
          token: fakeToken,
        })));
      }
      if (calls.length === 2) return new Response(null, { status: 307, headers: { Location: `${web}/decks` } });
      return new Response(null, { status: 204 });
    },
  });
  await client.login("fake-user", "fake-password");
  assert.deepEqual(calls, [
    `${web}/svc/account/login`,
    `${study}/account/ankiuser-login?t=${encodeURIComponent(fakeToken)}`,
    `${web}/decks`,
  ]);
});

function exchangeError(message: RegExp, status?: number) {
  return (error: unknown) => {
    assert.ok(error instanceof AnkiWebError);
    assert.match(error.message, message);
    if (status !== undefined) assert.equal(error.status, status);
    assert.equal(error.body, undefined);
    assert.equal(error.path, undefined);
    assert.equal(error.cause, undefined);
    for (const secret of [fakeToken, encodeURIComponent(fakeToken), fakeCookie, privateQuery]) {
      assert.ok(!error.message.includes(secret));
    }
    return true;
  };
}

for (const [name, location] of [
  ["unconfigured host", `https://other.example/next?${privateQuery}`],
  ["unconfigured port", `https://study.example:444/next?${privateQuery}`],
  ["userinfo on a configured origin", `https://fake-user:fake-pass@study.example:9443/next?${privateQuery}`],
]) {
  await test(`token exchange rejects ${name} before sending another request`, async () => {
    let calls = 0;
    const client = new AnkiWeb({
      baseUrl: webUrl,
      studyUrl,
      cookies: { "study.example": fakeCookie },
      fetch: async () => {
        calls++;
        return new Response(null, { status: 302, headers: { Location: location } });
      },
    });
    await assert.rejects(client.adoptLoginToken(fakeToken), exchangeError(/unsafe/i));
    assert.equal(calls, 1);
  });
}

await test("token exchange cannot downgrade HTTPS even to a configured HTTP origin", async () => {
  let calls = 0;
  const insecureWeb = "http://localhost:8000";
  const client = new AnkiWeb({
    baseUrl: insecureWeb,
    studyUrl,
    fetch: async () => {
      calls++;
      return new Response(null, { status: 302, headers: { Location: `${insecureWeb}/next?${privateQuery}` } });
    },
  });
  await assert.rejects(client.adoptLoginToken(fakeToken), exchangeError(/downgrade HTTPS/, 302));
  assert.equal(calls, 1);
});

for (const [name, status, location, message] of [
  ["HTTP error", 403, `/next?${privateQuery}`, /HTTP 403/],
  ["missing location", 302, undefined, /missing a location/],
  ["invalid location", 302, `https://[broken/next?${privateQuery}`, /invalid.*redirect/i],
] as const) {
  await test(`token exchange fails on ${name} without exposing response details`, async () => {
    let calls = 0;
    const client = new AnkiWeb({
      baseUrl: webUrl,
      studyUrl,
      fetch: async () => {
        calls++;
        return new Response(`${fakeToken} ${fakeCookie} ${privateQuery}`, {
          status,
          statusText: privateQuery,
          headers: location ? { Location: location } : {},
        });
      },
    });
    await assert.rejects(client.adoptLoginToken(fakeToken), exchangeError(message, status));
    assert.equal(calls, 1);
  });
}

await test("token exchange rejects an exhausted redirect chain", async () => {
  let calls = 0;
  const client = new AnkiWeb({
    baseUrl: webUrl,
    studyUrl,
    fetch: async () => {
      calls++;
      return new Response(null, { status: 302, headers: { Location: `/next?${privateQuery}` } });
    },
  });
  await assert.rejects(client.adoptLoginToken(fakeToken), exchangeError(/redirect limit/i));
  assert.equal(calls, 8);
});

await test("token exchange redacts fetch errors", async () => {
  const client = new AnkiWeb({
    baseUrl: webUrl,
    studyUrl,
    fetch: async (input) => { throw new Error(`Fetch failed for ${input}: ${fakeCookie}`); },
  });
  await assert.rejects(client.adoptLoginToken(fakeToken), exchangeError(/request failed/i));
});

export { failures };
