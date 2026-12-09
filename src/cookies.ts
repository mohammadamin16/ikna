/**
 * A tiny in-memory cookie jar keyed by host.
 *
 * AnkiWeb issues *different* session cookies for `ankiweb.net` and
 * `ankiuser.net` (the JWT payload differs: c:1 vs c:2), so a single
 * `Cookie` header cannot be reused across both hosts.
 */
export class CookieJar {
  private store = new Map<string, Map<string, string>>();

  /** Parse a raw `Cookie:` header value and attach it to one (or all) hosts. */
  static fromHeader(value: string, hosts: string[]): CookieJar {
    const jar = new CookieJar();
    for (const h of hosts) jar.setFromHeader(h, value);
    return jar;
  }

  /** Accepts `{ "ankiweb.net": "ankiweb=…; has_auth=1", … }`. */
  static fromRecord(rec: Record<string, string>): CookieJar {
    const jar = new CookieJar();
    for (const [h, v] of Object.entries(rec)) jar.setFromHeader(h, v);
    return jar;
  }

  /** Parse a raw `Cookie:` header value ("a=b; c=d"). */
  setFromHeader(host: string, header: string): void {
    const bucket = this.bucket(host);
    for (const part of header.split(";")) {
      const eq = part.indexOf("=");
      if (eq <= 0) continue;
      const name = part.slice(0, eq).trim();
      const value = part.slice(eq + 1).trim();
      if (name) bucket.set(name, value);
    }
  }

  /** Apply one or more `Set-Cookie` response headers for `host`. */
  setFromSetCookie(host: string, lines: string[]): void {
    for (const line of lines) {
      const [pair, ...attrs] = line.split(";");
      const eq = pair?.indexOf("=") ?? -1;
      if (!pair || eq <= 0) continue;
      const name = pair.slice(0, eq).trim();
      const value = pair.slice(eq + 1).trim();
      const expired = attrs.some((a) => {
        const [k, v] = a.split("=").map((s) => s.trim());
        if (k?.toLowerCase() !== "max-age") return false;
        return Number(v) <= 0;
      });
      if (expired || value === "") this.bucket(host).delete(name);
      else this.bucket(host).set(name, value);
    }
  }

  /** Serialise the jar for `host` into a `Cookie:` header value. */
  header(host: string): string | undefined {
    const bucket = this.store.get(host);
    if (!bucket || bucket.size === 0) return undefined;
    return [...bucket.entries()].map(([k, v]) => `${k}=${v}`).join("; ");
  }

  get(host: string, name: string): string | undefined {
    return this.store.get(host)?.get(name);
  }

  set(host: string, name: string, value: string): void {
    this.bucket(host).set(name, value);
  }

  /** `{ "ankiweb.net": "ankiweb=…; has_auth=1" }` */
  toRecord(): Record<string, string> {
    const out: Record<string, string> = {};
    for (const [host, bucket] of this.store) {
      if (bucket.size) out[host] = [...bucket].map(([k, v]) => `${k}=${v}`).join("; ");
    }
    return out;
  }

  isEmpty(): boolean {
    for (const b of this.store.values()) if (b.size) return false;
    return true;
  }

  private bucket(host: string) {
    let b = this.store.get(host);
    if (!b) this.store.set(host, (b = new Map()));
    return b;
  }
}
