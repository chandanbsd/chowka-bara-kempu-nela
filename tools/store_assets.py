#!/usr/bin/env python3
"""Makes every picture and film in store-assets/ from the game itself, and
checks them against each store's rules.
    python3 tools/store_assets.py            make everything, then check
    python3 tools/store_assets.py ios macos  only these folders
    python3 tools/store_assets.py check      only check
Needs a Mac with Godot and Xcode. The rules were read on 24 December 2026; the
pages they came from are listed in store-assets/README.md."""
import concurrent.futures, os, re, shutil, struct, subprocess, sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
OUT = os.path.join(ROOT, "store-assets")
G = os.environ.get("GODOT", os.path.expanduser("~/Applications/Godot.app/Contents/MacOS/Godot"))
MB = 1024 * 1024
FEWER = "without=places,rules"  # Google Play takes eight


def shots(folder, size, kind, *extra):
    look = "forward_plus" if kind == "desktop" else "mobile"
    return folder, [G, "--path", ROOT, "--rendering-method", look, "--resolution", "640x400", "--script",
                    "tools/store_pictures.gd", "--", f"{OUT}/{folder}", size, kind, *extra]


def scenes(folder, size, kind, *extra):
    job = shots(folder, size, kind, *extra)
    job[1][job[1].index("tools/store_pictures.gd")] = "tools/app_store_pictures.gd"
    return job


def art(path, size, shape, *extra):
    return path, [G, "--path", ROOT, "--resolution", "640x400", "--script", "tools/key_art.gd", "--", f"{OUT}/{path}", size, shape, *extra]


def film(path, size, kind):
    return path, [f"{ROOT}/tools/film.sh", size, kind, f"{OUT}/{path}"]


def copy(path, icon, size=None):
    return path, ["sips", "-s", "format", "png", *(["-z", str(size), str(size)] if size else []), f"{ROOT}/icons/{icon}", "--out", f"{OUT}/{path}"]


JOBS = [
    scenes("ios/screenshots-large-1320x2868", "1320x2868", "phone"),
    scenes("ios/kannada/screenshots-large-1320x2868", "1320x2868", "phone", "kn"),
    scenes("ios/screenshots-medium-1206x2622", "1206x2622", "phone"),
    scenes("ios/kannada/screenshots-medium-1206x2622", "1206x2622", "phone", "kn"),
    shots("ios/captures", "1320x2868", "phone"),
    film("ios/app-preview-886x1920.mp4", "886x1920", "phone"),
    art("ios/header-3840x1646.png", "3840x1646", "header"),
    art("ios/search-results-3840x2560.png", "3840x2560", "search"),
    copy("ios/icon-1024.png", "icon.png"),
    scenes("ipados/screenshots-13-inch-2752x2064", "2752x2064", "tablet"),
    scenes("ipados/kannada/screenshots-13-inch-2752x2064", "2752x2064", "tablet", "kn"),
    shots("ipados/captures", "2752x2064", "tablet"),
    film("ipados/app-preview-1600x1200.mp4", "1600x1200", "tablet"),
    copy("ipados/icon-1024.png", "icon.png"),
    scenes("macos/screenshots-2880x1800", "2880x1800", "desktop"),
    scenes("macos/kannada/screenshots-2880x1800", "2880x1800", "desktop", "kn"),
    shots("macos/captures", "2880x1800", "desktop"),
    film("macos/app-preview-1920x1080.mp4", "1920x1080", "desktop"),
    copy("macos/icon-1024.png", "macos.png"),
    shots("android/phone-1440x2560", "1440x2560", "phone", "caption", FEWER),
    shots("android/tablet-7-inch-1920x1080", "1920x1080", "tablet", "caption", FEWER),
    shots("android/tablet-10-inch-2560x1440", "2560x1440", "tablet", "caption", FEWER),
    art("android/feature-graphic-1024x500.jpg", "1024x500", "wide", "title"),
    copy("android/icon-512.png", "play_512.png"),
    shots("windows/screenshots-1920x1080", "1920x1080", "desktop", "png"),
    art("windows/super-hero-3840x2160.png", "3840x2160", "wide"),
    art("windows/poster-1440x2160.png", "1440x2160", "tall", "title"),
    art("windows/box-art-2160x2160.png", "2160x2160", "square", "title"),
    copy("windows/app-tile-300.png", "icon.png", 300),
    shots("linux/screenshots", "1600x1000", "desktop"),
    copy("linux/icon-512.png", "linux.png"),
    art("linux/banner-1920x640.jpg", "1920x640", "wide", "title"),
    art("social/github-1280x640.jpg", "1280x640", "wide", "title"),
    art("social/readme-hero-1600x700.jpg", "1600x700", "wide", "title"),
]

# path pattern: (sizes allowed, formats, largest file, how many, see-through allowed)
RULES = {
    r"ios/(kannada/)?(screenshots-large|captures)": ({(1320, 2868)}, "jpg png", None, (1, 10), False),
    r"ios/(kannada/)?screenshots-medium": ({(1206, 2622)}, "jpg png", None, (1, 10), False),
    r"ipados/(kannada/)?(screenshots|captures)": ({(2752, 2064)}, "jpg png", None, (1, 10), False),
    r"macos/(kannada/)?(screenshots|captures)": ({(2880, 1800)}, "jpg png", None, (1, 10), False),
    r"ios/header": ({(3840, 1646)}, "png", 500 * MB, (1, 1), False),
    r"ios/search-results": ({(3840, 2560)}, "jpg png", 500 * MB, (1, 1), False),
    r"(ios|ipados)/icon": ({(1024, 1024)}, "png", None, (1, 1), False),
    r"macos/icon": ({(1024, 1024)}, "png", None, (1, 1), True),
    r"android/phone": ({(1440, 2560)}, "jpg png", 8 * MB, (4, 8), False),
    r"android/tablet": ({(1920, 1080), (2560, 1440)}, "jpg png", 8 * MB, (4, 8), False),
    r"android/feature": ({(1024, 500)}, "jpg png", None, (1, 1), False),
    r"android/icon": ({(512, 512)}, "png", MB, (1, 1), True),
    r"windows/screenshots": ({(1920, 1080)}, "png", 50 * MB, (1, 10), False),
    r"windows/super-hero": ({(3840, 2160)}, "png", 50 * MB, (1, 1), False),
    r"windows/poster": ({(1440, 2160)}, "png", 50 * MB, (1, 1), False),
    r"windows/box-art": ({(2160, 2160)}, "png", 50 * MB, (1, 1), False),
    r"windows/app-tile": ({(300, 300)}, "png", 50 * MB, (1, 1), False),
    r"windows/trailer-thumbnail": ({(1920, 1080)}, "png", None, (1, 1), False),
    r"linux/screenshots": ({(1600, 1000)}, "jpg png", None, (1, 10), False),
    r"linux/icon": ({(512, 512)}, "png", None, (1, 1), True),
    r"linux/banner": ({(1920, 640)}, "jpg", None, (1, 1), False),
    r"social/": ({(1280, 640), (1600, 700)}, "jpg png", MB, (1, 1), False),
    r".*\.mp4": ({(886, 1920), (1600, 1200), (1920, 1080)}, "mp4", 500 * MB, (1, 1), False),
}


def make(job):
    path, command = job
    target = os.path.join(OUT, path)
    if "." not in os.path.basename(path):
        shutil.rmtree(target, ignore_errors=True)
        os.makedirs(target)
    else:
        os.makedirs(os.path.dirname(target), exist_ok=True)
    done = subprocess.run(command, capture_output=True, text=True)
    said = [l for l in (done.stdout + done.stderr).splitlines() if re.search(r"ERROR|rror:", l) and "shader_cache" not in l]
    ok = done.returncode == 0 and not said
    print(("made    " if ok else "FAILED  ") + path + ("" if ok else "\n   " + "\n   ".join(said[:5] or [done.stderr[-400:]])), flush=True)
    return ok


def measure(path):
    if path.endswith(".mp4"):
        # Straight from the file: how long it says it lasts, and how large. Each
        # part of it starts with its length and name, and some hold other parts.
        data, found = open(path, "rb").read(), {}

        def parts(at, end):
            while at + 8 <= end:
                length, name = struct.unpack(">I4s", data[at:at + 8])
                start = at + 8
                if length == 1:
                    length, start = struct.unpack(">Q", data[start:start + 8])[0], at + 16
                length = length or end - at
                if name in (b"moov", b"trak"):
                    parts(start, at + length)
                found.setdefault(name, []).append(data[start:start + 120])
                at += length

        parts(0, len(data))
        head = found[b"mvhd"][0]
        scale, length = struct.unpack(">II", head[12:20]) if head[0] == 0 else struct.unpack(">IQ", head[20:32])
        sizes = [struct.unpack(">II", t[76:84] if t[0] == 0 else t[88:96]) for t in found[b"tkhd"]]
        return max((w >> 16, h >> 16) for w, h in sizes), False, length / scale
    out = subprocess.run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", "-g", "hasAlpha", path], capture_output=True, text=True).stdout
    return tuple(int(re.search(rf"pixel{x}: (\d+)", out)[1]) for x in ("Width", "Height")), "hasAlpha: yes" in out, None


def check():
    wrong, files, groups = [], 0, {}
    for folder, _, names in os.walk(OUT):
        for name in sorted(names):
            path = os.path.join(folder, name)
            short = os.path.relpath(path, OUT)
            if name.endswith((".md", ".webp")) or name.startswith(".") or "emulator" in short:
                continue
            rule = next((RULES[r] for r in reversed(RULES) if re.match(r, short) and (".mp4" in r) == name.endswith(".mp4")), None)
            if rule is None:
                wrong.append(f"{short}: no rule for this file")
                continue
            files += 1
            size, clear, seconds = measure(path)
            sizes, kinds, largest, count, may_be_clear = rule
            groups.setdefault(os.path.dirname(short) if "/" in short and not name.endswith(".mp4") else short, []).append((name, count))
            if size not in sizes: wrong.append(f"{short}: is {size}, should be {sizes}")
            if name.rsplit(".", 1)[1] not in kinds.split(): wrong.append(f"{short}: should be {kinds}")
            if largest and os.path.getsize(path) > largest: wrong.append(f"{short}: too large")
            if clear and not may_be_clear: wrong.append(f"{short}: has see-through parts")
            if seconds is not None and not 15 <= seconds <= 30: wrong.append(f"{short}: lasts {seconds:.1f} s, should be 15 to 30")
    for group, found in groups.items():
        low, high = found[0][1]
        if high > 1 and not low <= len(found) <= high: wrong.append(f"{group}: {len(found)} pictures, should be {low} to {high}")
    print("\n".join(wrong) if wrong else f"all {files} files follow the rules")
    return not wrong


if __name__ == "__main__":
    only = sys.argv[1:]
    good = True
    if only != ["check"]:
        os.makedirs(OUT, exist_ok=True)
        open(os.path.join(OUT, ".gdignore"), "w").close()
        jobs = [j for j in JOBS if not only or any(j[0].startswith(o) for o in only)]
        with concurrent.futures.ThreadPoolExecutor(3) as pool:
            good = all(list(pool.map(make, jobs)))
        # The Windows trailer is the Mac film; its thumbnail is the hero picture.
        if os.path.exists(f"{OUT}/macos/app-preview-1920x1080.mp4") and os.path.isdir(f"{OUT}/windows"):
            shutil.copy(f"{OUT}/macos/app-preview-1920x1080.mp4", f"{OUT}/windows/trailer-1920x1080.mp4")
            subprocess.run(["sips", "-z", "1080", "1920", f"{OUT}/windows/super-hero-3840x2160.png", "--out", f"{OUT}/windows/trailer-thumbnail-1920x1080.png"], capture_output=True)
    sys.exit(0 if check() and good else 1)
