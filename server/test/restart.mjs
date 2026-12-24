// Checks that a game in progress survives the server going away and coming
// back. Runs its own server on another port, so it can stop it safely.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { spawn } from "node:child_process";

const PORT = 8799;
const BASE = `http://127.0.0.1:${PORT}`;
const kept = mkdtempSync(join(tmpdir(), "kempu-nela-"));

async function serve() {
  const child = spawn("npx", ["wrangler", "dev", "--port", `${PORT}`, "--ip", "127.0.0.1", "--persist-to", kept, "--show-interactive-dev-session=false"], { detached: true, stdio: "ignore" });
  for (let i = 0; i < 100; i++) {
    await new Promise((r) => setTimeout(r, 200));
    if (await fetch(BASE).then((r) => r.ok, () => false)) return child;
  }
  throw new Error("server did not start");
}
const stop = (child) => new Promise((done) => { child.on("exit", done); process.kill(-child.pid, "SIGTERM"); });
const seat = (code, token, returning) => new Promise((ok, no) => {
  const socket = new WebSocket(`ws://127.0.0.1:${PORT}/rooms/${code}/ws`);
  const seen = [];
  socket.onopen = () => socket.send(JSON.stringify({ t: "join", token, returning }));
  socket.onmessage = (e) => {
    const m = JSON.parse(e.data);
    seen.push(m);
    if (m.t === "welcome") ok({ socket, seen, welcome: m });
    if (m.t === "error") no(new Error(m.error));
  };
});
const settle = () => new Promise((r) => setTimeout(r, 300));

let server = await serve();
try {
  const room = await (await fetch(`${BASE}/rooms`, { method: "POST", body: JSON.stringify({ seats: [0, 4, 0, 4], rules: { pairs: true } }) })).json();
  const friend = randomBytes(20).toString("hex");
  const a = await seat(room.code, room.token, true);
  await seat(room.code, friend, false);
  for (let n = 0; n < 5; n++) a.socket.send(JSON.stringify({ t: "throw", n, seat: 0 }));
  await settle();
  const before = a.seen.filter((m) => m.t === "act").map((m) => m.entry);
  assert.equal(before.length, 5);
  await stop(server);
  server = await serve();
  const back = await seat(room.code, friend, true);
  assert.equal(back.welcome.seat, 2);
  assert.equal(back.welcome.rules.pairs, true);
  assert.deepEqual(back.welcome.log, before);
  console.log("ok    a game survives the server restarting");
} finally {
  await stop(server);
}
process.exit(0);
