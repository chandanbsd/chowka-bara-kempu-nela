import { Room, type Env } from "./room";
export { Room };

// Letters and digits that cannot be mistaken for each other, and no vowels,
// so a code never spells a word.
const ALPHABET = "BCDFGHJKMNPQRTVWXYZ2346789";
const CODE = /^[BCDFGHJKMNPQRTVWXYZ2346789]{6}$/;

function newCode(): string {
  let code = "";
  while (code.length < 6) {
    const byte = crypto.getRandomValues(new Uint8Array(1))[0];
    // Skip the uneven top of the range so every letter is equally likely.
    if (byte < 256 - (256 % ALPHABET.length)) code += ALPHABET[byte % ALPHABET.length];
  }
  return code;
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);
    // Used only to slow down floods. It is never stored.
    const caller = request.headers.get("CF-Connecting-IP") ?? "local";

    if (request.method === "GET" && url.pathname === "/") {
      return new Response("Kempu Nela rooms");
    }
    if (request.method === "POST" && url.pathname === "/rooms") {
      if (!(await env.CREATE_LIMIT.limit({ key: caller })).success) return problem(429, "busy");
      const body = await request.text();
      if (body.length > 2000) return problem(413, "bad_request");
      let wanted: unknown;
      try {
        wanted = JSON.parse(body);
      } catch {
        return problem(400, "bad_request");
      }
      for (let attempt = 0; attempt < 5; attempt++) {
        const code = newCode();
        const made = await env.ROOMS.getByName(code).create(code, wanted);
        if (made === "bad_request") return problem(400, "bad_request");
        if (made !== "taken") return Response.json({ code, seat: made.seat, token: made.token });
      }
      return problem(503, "busy");
    }
    const match = url.pathname.match(/^\/rooms\/([^/]+)\/ws$/);
    if (match) {
      const code = match[1].toUpperCase();
      if (!CODE.test(code)) return problem(404, "no_room");
      if (request.headers.get("Upgrade")?.toLowerCase() !== "websocket") return problem(426, "bad_request");
      if (!(await env.JOIN_LIMIT.limit({ key: caller })).success) return problem(429, "busy");
      return env.ROOMS.getByName(code).fetch(request);
    }
    return problem(404, "not_found");
  },
} satisfies ExportedHandler<Env>;

function problem(status: number, error: string): Response {
  return Response.json({ error }, { status });
}
