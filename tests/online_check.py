#!/usr/bin/env python3
"""Plays whole online games between several copies of the game, all at once,
and checks that every copy ends the same. Starts its own room server.
    python3 tests/online_check.py [part of a name ...]
"""
import os, re, subprocess, sys, tempfile, threading, time
import room_server

GODOT = os.environ.get("GODOT", os.path.expanduser("~/Applications/Godot.app/Contents/MacOS/Godot"))
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
LIMIT = 60 * float(os.environ.get("PATIENCE", 1))  # more for slow build machines
room_server.start()
GAMES = {
    "two people": [["make", "0404"], ["join", "x"]],
    "dropped lines, with a computer": [["make", "0204", "drops"], ["join", "x", "drops"]],
    "dropped lines 2": [["make", "0204", "drops"], ["join", "x", "drops"]],
    "dropped lines 3": [["make", "0002", "drops"], ["join", "x", "drops"], ["join", "x", "drops"]],
    "wifi, two people": [["make", "0404", "wifi"], ["join", "x", "wifi"]],
    "wifi, dropped lines": [["make", "0204", "wifi", "drops"], ["join", "x", "wifi", "drops"]],
    "wifi, one leaves and comes back": [["make", "0400", "wifi"], ["join", "x", "wifi", "vanish"], ["join", "x", "wifi"]],
    "wifi, the host leaves and comes back": [["make", "0004", "wifi", "hostaway"], ["join", "x", "wifi"], ["join", "x", "wifi"]],
    "one leaves and comes back": [["make", "0400"], ["join", "x", "vanish"], ["join", "x"]],
    "7x7, two people": [["make", "0404", "big"], ["join", "x"]],
    "wifi, 7x7, dropped lines": [["make", "0404", "wifi", "drops", "big"], ["join", "x", "wifi", "drops"]],
}
NOISE = re.compile(r"^\s*$|Godot Engine|leaked|cleanup|resources still|clear \(")


def godot(*args):
    return [GODOT, "--headless", "--fixed-fps", "12", "--path", HERE, *args]


loads = subprocess.run(godot("--check-only", "--script", "res://tests/online_game.gd"), capture_output=True, text=True, timeout=LIMIT / 2)
if "ERROR" in loads.stdout + loads.stderr:
    sys.exit("\n".join(l for l in (loads.stdout + loads.stderr).splitlines() if "ERROR" in l or "at:" in l)[:1500])

folder = tempfile.mkdtemp()
failed = []


def play(name, copies):
    code = os.path.join(folder, re.sub(r"\W", "", name))
    began = time.time()
    running = [subprocess.Popen(godot("--script", "tests/online_game.gd", "--", role, code, *rest),
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
                                env={**os.environ, "KEMPU_NELA_WIFI_PORT": str(28800 + list(GAMES).index(name))}) for role, *rest in copies]
    lines, ends = [], set()
    for copy in running:
        try:
            out, _ = copy.communicate(timeout=max(1, LIMIT - (time.time() - began)))
        except subprocess.TimeoutExpired:
            copy.kill()
            out = copy.communicate()[0] + "\nran out of time"
        kept = [l for l in out.splitlines() if not NOISE.search(l)][:12]
        lines += kept
        ends.update(re.findall(r"winner \d.*?end \w+", out))
        if copy.returncode != 0 or any("ERROR" in l for l in kept):
            failed.append(name)
    if len(ends) != 1:
        failed.append(name)
    print(f"{'FAIL' if name in failed else 'ok  '}  {name} ({time.time() - began:.0f} s)\n      " + "\n      ".join(lines), flush=True)


only = sys.argv[1:]
threads = [threading.Thread(target=play, args=item) for item in GAMES.items() if not only or any(o in item[0] for o in only)]
[t.start() for t in threads]
[t.join() for t in threads]
sys.exit(1 if failed else 0)
