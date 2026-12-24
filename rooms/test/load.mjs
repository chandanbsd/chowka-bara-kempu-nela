// Many two-player games at once, on one processor with a memory limit.
//   node test/load.mjs [rooms] [seconds between moves] [seconds to run]
import { randomBytes } from "node:crypto";
import { execFileSync } from "node:child_process";
import { serve, stop, freshDatabase } from "./server.mjs";
const rooms = +(process.argv[2] ?? 500), gap = +(process.argv[3] ?? 3) * 1000, run = +(process.argv[4] ?? 12) * 1000;
const PORT = 8700 + Math.floor(Math.random() * 80), HOST = `127.0.0.1:${PORT}`;
const server = await serve(PORT, freshDatabase(), { DOTNET_PROCESSOR_COUNT: "1", DOTNET_GCHeapHardLimit: "0x12C00000", MAX_CONNECTIONS: "20000" });
const usage = () => {
  const [kb, time] = execFileSync("ps", ["-o", "rss=,time=", "-p", `${server.pid}`]).toString().trim().split(/\s+/);
  return { mb: Math.round(kb / 1024), cpu: time.split(":").reduce((a, b) => a * 60 + +b, 0) };
};
const idle = usage().mb, waits = []; let lost = 0, dropped = 0, ending = false;
const sit = (code, token, returning) => new Promise((ok) => {
  const socket = new WebSocket(`ws://${HOST}/rooms/${code}/ws`);
  socket.onclose = () => { if (!ending) dropped++; };
  socket.onopen = () => socket.send(JSON.stringify({ t: "join", token, returning }));
  socket.onmessage = (e) => { const m = JSON.parse(e.data); if (m.t === "welcome") ok(socket); };
});
const games = [];
for (let i = 0; i < rooms; i += 50) games.push(...await Promise.all(Array.from({ length: Math.min(50, rooms - i) }, async () => {
  const room = await (await fetch(`http://${HOST}/rooms`, { method: "POST", body: '{"seats":[0,4,0,4]}' })).json();
  const maker = await sit(room.code, room.token, true), friend = await sit(room.code, randomBytes(20).toString("hex"), false);
  const game = { maker, n: 0, sent: 0 };
  friend.onmessage = (e) => { const m = JSON.parse(e.data); if (m.t === "act") { waits.push(performance.now() - game.sent); game.n = m.entry.n + 1; game.sent = 0; } };
  return game;
})));
const before = usage(), began = performance.now(), timers = [];
for (const game of games) setTimeout(() => {
  const go = () => { if (game.sent) { lost++; return; } game.sent = performance.now(); game.maker.send(JSON.stringify({ t: "throw", n: game.n, seat: 0 })); };
  go(); timers.push(setInterval(go, gap));
}, Math.random() * gap);
await new Promise((r) => setTimeout(r, run));
const after = usage(), took = (performance.now() - began) / 1000;
timers.forEach(clearInterval); ending = true;
waits.sort((a, b) => a - b);
const at = (p) => waits[Math.floor(waits.length * p)]?.toFixed(1);
console.log(`${rooms} games, ${rooms * 2} players: ${(waits.length / took).toFixed(0)} moves/s, median ${at(.5)} ms, 99% ${at(.99)} ms, CPU ${((after.cpu - before.cpu) / took * 100).toFixed(0)}% of one core, memory ${after.mb} MB (idle ${idle}), late ${lost}, dropped ${dropped}`);
await stop(server, "SIGKILL"); process.exit(lost + dropped ? 1 : 0);
