// Starts the built server on a spare port with its own throwaway database.
import { spawn } from "node:child_process";
import { mkdtempSync } from "node:fs";
import { tmpdir } from "node:os";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
const dll = join(dirname(fileURLToPath(import.meta.url)), "../bin/out/KempuNelaRooms.dll");
export const freshDatabase = () => join(mkdtempSync(join(tmpdir(), "kempu-nela-")), "rooms.db");
export async function serve(port, database, env = {}) {
  const child = spawn("dotnet", [dll], {
    stdio: ["ignore", "inherit", "inherit"],
    env: { ...process.env, ASPNETCORE_URLS: `http://127.0.0.1:${port}`, DATABASE_PATH: database, CREATE_PER_MINUTE: "100000", JOIN_PER_MINUTE: "100000", ...env },
  });
  child.gone = new Promise((done) => child.on("exit", done));
  for (let i = 0; i < 100; i++) {
    if (await fetch(`http://127.0.0.1:${port}/healthz`).then((r) => r.ok, () => false)) return child;
    await new Promise((r) => setTimeout(r, 100));
  }
  child.kill("SIGKILL");
  throw new Error("server did not start");
}
export const stop = (child, how = "SIGTERM") => { child.kill(how); return child.gone; };
