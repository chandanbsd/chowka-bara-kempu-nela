#!/usr/bin/env python3
"""Runs every check that needs no window, side by side.  python3 tests/all.py
The online ones need the room server: (cd server && npm run dev)"""
import os, re, subprocess, sys, time
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
G = os.environ.get("GODOT", os.path.expanduser("~/Applications/Godot.app/Contents/MacOS/Godot"))
fast = [G, "--headless", "--fixed-fps", "12", "--path", ROOT, "--script"]
jobs = {
    "rules": [G, "--headless", "--path", ROOT, "--script", "tests/run_tests.gd"],
    "shells": [G, "--headless", "--path", ROOT, "--script", "tests/sim_check.gd"],
    "game, 2 seats": fast + ["tests/full_game.gd", "--", "2", "plain", "21"],
    "game, 4 seats": fast + ["tests/full_game.gd", "--", "4", "plain", "22"],
    "game, pairs": fast + ["tests/full_game.gd", "--", "3", "pairs", "23"],
    "game, entry": fast + ["tests/full_game.gd", "--", "4", "entry", "24"],
    "joining problems": [G, "--headless", "--path", ROOT, "--script", "tests/online_errors.gd"],
    "rooms": ["node", os.path.join(ROOT, "server/test/rooms.mjs")],
    "restart": ["node", "test/restart.mjs"],
}
began = time.time()
running = {name: subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                  cwd=os.path.join(ROOT, "server") if name == "restart" else ROOT) for name, cmd in jobs.items()}
bad = 0
for name, job in running.items():
    try:
        out = job.communicate(timeout=max(1, 75 - (time.time() - began)))[0]
    except subprocess.TimeoutExpired:
        job.kill()
        out = job.communicate()[0] + "\nran out of time"
    lines = [l for l in out.splitlines() if l.strip() and not re.search(r"Godot Engine|leaked|cleanup|resources still|clear \(", l)]
    failed = job.returncode != 0 or any("ERROR" in l for l in lines)
    bad += failed
    print(f"{'FAIL' if failed else 'ok  '}  {name}: " + ("\n        ".join(lines[-12:]) if failed else lines[-1]))
print(f"{len(jobs) - bad} of {len(jobs)} passed in {time.time() - began:.0f} s")
sys.exit(1 if bad else 0)
