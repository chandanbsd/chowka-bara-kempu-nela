// A game must survive a polite stop and a sudden kill. Floods must be limited,
// and a full line must be answered on the way out so devices reconnect.
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { serve, stop, freshDatabase } from "./server.mjs";
const PORT = 8798, BASE = `http://127.0.0.1:${PORT}`, database = freshDatabase();
const make = (headers = {}) => fetch(`${BASE}/rooms`, { method: "POST", headers, body: JSON.stringify({ seats: [0, 4, 0, 4], rules: { pairs: true } }) });
const seat = (code, token, returning) => new Promise((ok, no) => {
  const socket = new WebSocket(`ws://127.0.0.1:${PORT}/rooms/${code}/ws`);
  const line = { socket, acts: [], closed: new Promise((r) => (socket.onclose = (e) => r(e.code))) };
  socket.onerror = () => {};
  socket.onopen = () => socket.send(JSON.stringify({ t: "join", token, returning }));
  socket.onmessage = (e) => {
    const m = JSON.parse(e.data);
    if (m.t === "act") line.acts.push(m.entry);
    if (m.t === "welcome") ok(Object.assign(line, { welcome: m }));
    if (m.t === "error") no(new Error(m.error));
  };
});
let server = await serve(PORT, database);
try {
  const room = await (await make()).json(), friend = randomBytes(20).toString("hex");
  let a = await seat(room.code, room.token, true), kept = [];
  await seat(room.code, friend, false);
  for (const how of ["SIGTERM", "SIGKILL"]) {
    for (let i = 0; i < 5; i++) {
      a.socket.send(JSON.stringify({ t: "throw", n: kept.length + i, seat: 0 }));
      while (a.acts.length <= i) await new Promise((r) => setTimeout(r, 2));
    }
    kept = [...kept, ...a.acts];
    const began = Date.now();
    await stop(server, how);
    if (how === "SIGTERM") assert.equal(await a.closed, 1001);
    assert.ok(Date.now() - began < 5000, "stops promptly");
    server = await serve(PORT, database);
    a = await seat(room.code, room.token, true);
    assert.deepEqual(a.welcome.log, kept);
    assert.equal(a.welcome.rules.pairs, true);
    console.log(`ok    a game survives ${how}`);
  }
  await stop(server);
  server = await serve(PORT, database, { CREATE_PER_MINUTE: "3", BEHIND_PROXY: "true" });
  const from = async (who) => (await make({ "X-Forwarded-For": who })).status;
  const seen = [];
  for (let i = 0; i < 4; i++) seen.push(await from(`9.9.9.${i}, 1.1.1.1`));
  assert.deepEqual(seen, [200, 200, 200, 429]);
  assert.equal(await from("2.2.2.2"), 200);
  console.log("ok    callers are limited separately, and cannot fake their address");
} finally { await stop(server); }
process.exit(0);
