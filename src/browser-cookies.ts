/**
 * Import AnkiWeb session cookies straight out of a local Chromium-family
 * browser (Brave / Chrome / Edge / Chromium / Arc), on macOS.
 *
 * Browser cookie DBs are free to read while the browser is running, so this
 * needs no DevTools and no copy-paste. The values are AES-encrypted with a key
 * the OS keeps in the login keychain ("<Browser> Safe Storage"); `security`
 * reads it for us.
 *
 * Caveat: a session cookie you imported once can be replaced by the browser at
 * any time (AnkiWeb re-issues the JWT). Re-run `importCookies()` when calls
 * start returning 403.
 */
import { execFileSync } from "node:child_process";
import crypto from "node:crypto";
import { copyFileSync, existsSync, mkdtempSync, readFileSync } from "node:fs";
import { tmpdir } from "node:os";
import path from "node:path";

export type BrowserName = "brave" | "chrome" | "edge" | "chromium" | "arc";

const BROWSERS: Record<BrowserName, { app: string; dir: string; service: string }> = {
  brave: { app: "Brave Browser", dir: "BraveSoftware/Brave-Browser", service: "Brave Safe Storage" },
  chrome: { app: "Google Chrome", dir: "Google/Chrome", service: "Chrome Safe Storage" },
  edge: { app: "Microsoft Edge", dir: "Microsoft Edge", service: "Microsoft Edge Safe Storage" },
  chromium: { app: "Chromium", dir: "Chromium", service: "Chromium Safe Storage" },
  arc: { app: "Arc", dir: "Arc/User Data", service: "Arc Safe Storage" },
};

const HOSTS = ["ankiweb.net", "ankiuser.net"];

export interface ImportOptions {
  /** Browser to read from. Default "brave". */
  browser?: BrowserName;
  /** Profile directory name, default "Default". */
  profile?: string;
}

/** Find the cookie DB for the given browser/profile, or throw a helpful error. */
export function cookieDbPath(opts: ImportOptions = {}): string {
  const browser = opts.browser ?? "brave";
  const spec = BROWSERS[browser];
  if (!spec) throw new Error(`Unknown browser "${browser}". Known: ${Object.keys(BROWSERS).join(", ")}`);
  const base = path.join(process.env.HOME ?? "", "Library", "Application Support", spec.dir, opts.profile ?? "Default", "Cookies");
  if (!existsSync(base)) throw new Error(`Cookie database not found: ${base}`);
  return base;
}

/** Read + decrypt the AnkiWeb cookies. Returns `{ "ankiweb.net": "ankiweb=…", … }`. */
export function importCookies(opts: ImportOptions = {}): Record<string, string> {
  const browser = opts.browser ?? "brave";
  const dbPath = cookieDbPath(opts);

  // Copy: the live DB is usually WAL-locked by the browser.
  const dir = mkdtempSync(path.join(tmpdir(), "ikna-cookies-"));
  const copy = path.join(dir, "Cookies");
  copyFileSync(dbPath, copy);

  const rows = execFileSync("sqlite3", [
    copy,
    `SELECT host_key || '\t' || name || '\t' || hex(encrypted_value) FROM cookies WHERE host_key IN (${HOSTS.map(
      (h) => `'${h}'`,
    ).join(",")});`,
  ])
    .toString()
    .trim();

  if (!rows) throw new Error(`No AnkiWeb cookies in ${dbPath}. Log in to ankiweb.net in ${browser} first.`);

  const key = storageKey(BROWSERS[browser].service);
  const byHost = new Map<string, string[]>();
  for (const line of rows.split("\n")) {
    const [host, name, hex] = line.split("\t");
    if (!host || !name || !hex) continue;
    const value = decryptValue(Buffer.from(hex, "hex"), key, host);
    if (value === undefined) continue;
    const list = byHost.get(host) ?? [];
    list.push(`${name}=${value}`);
    byHost.set(host, list);
  }

  const out: Record<string, string> = {};
  for (const [host, pairs] of byHost) out[host] = pairs.join("; ");
  return out;
}

/** Read the browser's encryption password out of the macOS keychain. */
function storageKey(service: string): Buffer {
  let password: string;
  try {
    password = execFileSync("security", ["find-generic-password", "-w", "-s", service], { stdio: ["ignore", "pipe", "pipe"] })
      .toString()
      .trim();
  } catch {
    throw new Error(
      `Could not read "${service}" from the login keychain. ` +
        `Allow access when macOS prompts, or pass a Cookie header manually (ANKIWEB_COOKIE).`,
    );
  }
  // Chromium derives the AES-128 key as PBKDF2-SHA1(password, "saltysalt", 1003) → 16 bytes.
  return crypto.pbkdf2Sync(password, "saltysalt", 1003, 16, "sha1");
}

function decryptValue(enc: Buffer, key: Buffer, host: string): string | undefined {
  const prefix = enc.subarray(0, 3).toString("latin1");
  if (prefix === "v10" || prefix === "v11") {
    try {
      const decipher = crypto.createDecipheriv("aes-128-cbc", key, Buffer.alloc(16, 0x20));
      let plain = Buffer.concat([decipher.update(enc.subarray(3)), decipher.final()]);
      // Newer Chromium prepends SHA-256(host_key) to the plaintext.
      if (plain.length > 32) {
        const digest = crypto.createHash("sha256").update(host).digest();
        if (plain.subarray(0, 32).equals(digest)) plain = plain.subarray(32);
      }
      return plain.toString("utf8");
    } catch {
      return undefined;
    }
  }
  if (prefix === "v20") {
    // App-bound encryption (AES-GCM keyed per app) — not supported here.
    return undefined;
  }
  // Unencrypted (some Linux builds).
  return enc.toString("utf8");
}

/** Quick manual check: `npx tsx -e '…'` replacement. */
export function describeCookies(cookies: Record<string, string>): string {
  return Object.entries(cookies)
    .map(([host, header]) => `${host}: ${header.replace(/(ankiweb=[^;]{12})[^;]*/, "$1…")}`)
    .join("\n");
}

if (process.argv[1]?.endsWith("browser-cookies.ts")) {
  console.log(describeCookies(importCookies({ browser: (process.argv[2] as BrowserName) || "brave" })));
}
