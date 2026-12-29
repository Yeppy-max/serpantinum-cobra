#!/usr/bin/env python3
"""The slow work of Cobra: thumbnails, palettes, downloads and commands of your own.

Every answer is JSON, one object per line. Only python3 is required. ffmpeg makes the
thumbnails and matugen the palettes. Without one of them the rest still works.

    cobra.py index --cache DIR [--flat] -- FOLDER...
    cobra.py still --cache DIR -- VIDEO
    cobra.py schemes --cache DIR -- PICTURE
    cobra.py themes -- FOLDER...
    cobra.py fetch (--to FILE | --cache DIR --limit MB) -- URL
    cobra.py run --path FILE --output NAME [--output NAME] -- COMMAND
"""

import argparse
import colorsys
import concurrent.futures
import hashlib
import json
import math
import os
import re
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.parse
import urllib.request

VERSION = 1  # raise it when the same file should be looked at again
PICTURES = (".jpg", ".jpeg", ".png", ".webp", ".bmp", ".gif", ".avif")
VIDEOS = (".mp4", ".mkv", ".mov", ".webm")
SCHEMES = ("tonal-spot", "vibrant", "expressive", "fidelity", "content", "fruit-salad", "rainbow", "neutral", "monochrome")
ROLES = {
    "primary": "primary",
    "secondary": "secondary",
    "tertiary": "tertiary",
    "container": "primary_container",
    "surface": "surface_container",
    "text": "on_surface",
}
THUMB_HEIGHT = 540
STILL_WIDTH = 2560
GRID = 32  # the picture is shrunk to this many pixels a side to find its colour
GREY = 0.07  # below this mean chroma a picture has no colour of its own
MOST_BYTES = 120 * 1024 * 1024
AGENT = "Cobra for Serpantinum (https://github.com/Yeppy-max/serpantinum-cobra)"


class Failure(Exception):
    def __init__(self, code, detail=""):
        super().__init__(code)
        self.code = code
        self.detail = detail


_talking = threading.Lock()


def say(**answer):
    with _talking:
        try:
            sys.stdout.write(json.dumps(answer, ensure_ascii=False, separators=(",", ":")) + "\n")
            sys.stdout.flush()
        except BrokenPipeError:
            os._exit(0)  # the shell is gone


def write_whole(path, data):
    """Either the old file or the new one, never half of one."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    handle, draft = tempfile.mkstemp(prefix=".cobra-", dir=os.path.dirname(path))
    try:
        with os.fdopen(handle, "wb") as file:
            file.write(data)
        os.chmod(draft, 0o644)
        os.replace(draft, path)
    except BaseException:
        os.unlink(draft)
        raise


# Colours


def split_hex(value):
    return tuple(int(value[i:i + 2], 16) for i in (1, 3, 5))


def main_colour(pixels):
    """The hue most of the picture has, weighted by how strong it is there, and whether it has one."""
    bins = [0.0] * 36
    chroma_sum = 0
    count = len(pixels) // 3
    if count == 0:
        return 0, True, "#808080"
    for i in range(0, count * 3, 3):
        r, g, b = pixels[i:i + 3]
        chroma = max(r, g, b) - min(r, g, b)
        chroma_sum += chroma
        if chroma > 12:
            hue = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)[0]
            bins[int(hue * 36) % 36] += chroma
    best = max(range(36), key=lambda at: bins[at - 1] / 2 + bins[at] + bins[(at + 1) % 36] / 2)
    # The mean of the winning hue and its neighbours, as directions, because 359 and 1 are next to each other
    x = y = 0.0
    for at in (best - 1, best, best + 1):
        angle = math.radians((at % 36) * 10 + 5)
        x += math.cos(angle) * bins[at % 36]
        y += math.sin(angle) * bins[at % 36]
    hue = round(math.degrees(math.atan2(y, x)) % 360) % 360 if x or y else 0
    grey = chroma_sum / count / 255 < GREY
    r, g, b = colorsys.hsv_to_rgb(hue / 360, 0 if grey else 0.6, 0.8)
    return hue, grey, "#%02x%02x%02x" % (round(r * 255), round(g * 255), round(b * 255))


def config_for_matugen(cache):
    """An empty one, so that nobody's own templates and hooks run for every picture in a folder."""
    path = os.path.join(cache, "matugen.toml")
    if not os.path.isfile(path):
        write_whole(path, b"[config]\n\n[templates]\n")
    return path


def palette(picture, cache, scheme="tonal-spot"):
    """{"dark": {role: hex}, "light": {role: hex}}, or None when matugen is missing or fails."""
    if not shutil.which("matugen"):
        return None
    argv = ["matugen", "image", picture, "-c", config_for_matugen(cache), "--dry-run", "-m", "dark",
            "-t", "scheme-" + scheme, "--source-color-index", "0", "-j", "hex"]
    try:
        done = subprocess.run(argv, stdin=subprocess.DEVNULL, capture_output=True, timeout=30, check=False)
        colours = json.loads(done.stdout)["colors"]
        out = {}
        for mode in ("dark", "light"):
            out[mode] = {}
            for name, role in ROLES.items():
                value = colours[role][mode]
                value = value.get("color") or value.get("hex") if isinstance(value, dict) else value
                if not re.fullmatch("#[0-9a-fA-F]{6}", value):
                    return None
                out[mode][name] = value.lower()
        return out
    except (OSError, ValueError, KeyError, TypeError, AttributeError, subprocess.SubprocessError):
        return None


# Thumbnails


def source(path):
    """How ffmpeg gets the file. A picture comes through a pipe: in a name, ffmpeg would read %d as a number."""
    if path.lower().endswith(VIDEOS + (".avif",)):
        return ["-i", "file:" + path], None
    return ["-i", "pipe:0"], path


def ffmpeg(before, path, after, timeout=60):
    where, piped = source(path)
    argv = ["ffmpeg", "-hide_banner", "-nostdin", "-y"] + before + where + after
    if piped:
        argv.remove("-nostdin")
    try:
        with open(piped or os.devnull, "rb") as stdin:
            return subprocess.run(argv, stdin=stdin, capture_output=True, timeout=timeout, check=False)
    except FileNotFoundError:
        raise Failure("no_ffmpeg") from None
    except (OSError, subprocess.SubprocessError) as problem:
        raise Failure("unreadable", str(problem)) from None


def thumbnail(path, target):
    """Writes a small JPEG. Gives back width, height and the pixels of an even smaller one."""
    video = path.lower().endswith(VIDEOS)
    draft = target + ".part.jpg"
    after = ["-map", "0:v:0", "-frames:v", "1", "-vf", "scale=-2:'min(%d,ih)':flags=area" % THUMB_HEIGHT, "-pix_fmt", "yuvj420p",
             "-q:v", "4", draft, "-map", "0:v:0", "-frames:v", "1", "-vf", "scale=%d:%d:flags=area" % (GRID, GRID),
             "-pix_fmt", "rgb24", "-f", "rawvideo", "pipe:1"]
    os.makedirs(os.path.dirname(target), exist_ok=True)
    try:
        # A video often begins with black. One shorter than a second has no frame there.
        for before in (["-ss", "1"], []) if video else ([],):
            done = ffmpeg(before, path, after)
            if done.returncode == 0 and len(done.stdout) >= GRID * GRID * 3 and os.path.isfile(draft):
                size = re.search(rb"Stream #0:\d+.*?Video:.*?\b(\d{2,5})x(\d{2,5})\b", done.stderr)
                os.replace(draft, target)
                return int(size[1]) if size else 0, int(size[2]) if size else 0, done.stdout[:GRID * GRID * 3]
        lines = done.stderr.decode("utf-8", "replace").strip().splitlines()
        raise Failure("unreadable", lines[-1] if lines else "")
    finally:
        if os.path.exists(draft):
            os.unlink(draft)


def look_at(path, key, cache):
    """What there is to know about one file. Raises Failure when it is not a picture."""
    target = os.path.join(cache, "thumbs", key + ".jpg")
    width, height, pixels = thumbnail(path, target)
    hue, grey, colour = main_colour(pixels)
    return {"v": VERSION, "k": key, "w": width, "h": height, "hue": hue, "grey": grey, "colour": colour,
            "palette": palette(target, cache)}


# The library


def wallpapers(folders, deep):
    """Every picture and video, each file once, even when one folder is inside another."""
    seen = set()
    for folder in folders:
        folder = os.path.abspath(os.path.expanduser(folder))
        for where, inside, names in os.walk(folder, followlinks=True):
            here = os.path.realpath(where)
            if ("dir", here) in seen:
                inside[:] = []
                continue
            seen.add(("dir", here))
            inside[:] = sorted(name for name in inside if not name.startswith(".")) if deep else []
            for name in sorted(names):
                if name.startswith(".") or not name.lower().endswith(PICTURES + VIDEOS):
                    continue
                path = os.path.join(where, name)
                try:
                    facts = os.stat(path)
                except OSError:
                    continue
                yield path, facts


def key_of(path, facts):
    return hashlib.sha1(("%s\0%d\0%d" % (path, facts.st_mtime_ns, facts.st_size)).encode("utf-8", "surrogateescape")).hexdigest()[:20]


def read_index(path):
    try:
        with open(path, encoding="utf-8") as file:
            known = json.load(file)
        return known if isinstance(known, dict) else {}
    except (OSError, ValueError):
        return {}


def describe(path, facts, entry, cache):
    item = {"path": path, "time": int(facts.st_mtime), "bytes": facts.st_size, "video": path.lower().endswith(VIDEOS)}
    if entry:
        item.update(w=entry["w"], h=entry["h"], hue=entry["hue"], grey=entry["grey"], colour=entry["colour"],
                    palette=entry["palette"], thumb=os.path.join(cache, "thumbs", entry["k"] + ".jpg"))
    return item


def index(folders, cache, deep):
    store = os.path.join(cache, "index.json")
    known = read_index(store)
    has_matugen = shutil.which("matugen") is not None
    fresh = {}
    waiting = []
    listing = []
    for path, facts in wallpapers(folders, deep):
        try:
            path.encode("utf-8")
        except UnicodeEncodeError:
            continue  # the shell cannot name such a file either
        key = key_of(path, facts)
        entry = known.get(path)
        good = (isinstance(entry, dict) and entry.get("v") == VERSION and entry.get("k") == key
                and (entry.get("bad") or os.path.isfile(os.path.join(cache, "thumbs", key + ".jpg")))
                and not (has_matugen and not entry.get("bad") and entry.get("palette") is None and not entry.get("tried")))
        if good and entry.get("bad"):
            fresh[path] = entry
            continue
        if good:
            fresh[path] = entry
        else:
            waiting.append((path, facts, key))
        listing.append(describe(path, facts, entry if good else None, cache))
    say(kind="list", items=listing, waiting=len(waiting))

    has_ffmpeg = shutil.which("ffmpeg") is not None
    failed = 0
    if waiting and has_ffmpeg:
        def work(job):
            path, facts, key = job
            try:
                entry = look_at(path, key, cache)
                if has_matugen:
                    entry["tried"] = True
                return path, facts, entry
            except Failure as problem:
                return path, facts, {"v": VERSION, "k": key, "bad": problem.code}

        batch = []
        spoken = saved = time.monotonic()
        # Half of the processor at most, so that nothing else gets slow
        with concurrent.futures.ThreadPoolExecutor(max(1, min(6, (os.cpu_count() or 2) // 2))) as pool:
            for path, facts, entry in pool.map(work, waiting):
                fresh[path] = entry
                if entry.get("bad"):
                    failed += 1
                    batch.append({"path": path, "bad": True})
                else:
                    batch.append(describe(path, facts, entry, cache))
                now = time.monotonic()
                if now - spoken > 0.25 or len(batch) >= 24:
                    say(kind="items", items=batch)
                    batch = []
                    spoken = now
                if now - saved > 10:
                    write_whole(store, json.dumps(fresh).encode())
                    saved = now
        if batch:
            say(kind="items", items=batch)

    # A folder that is away, such as a disk that is not plugged in, keeps what is known about it
    gone = [os.path.abspath(os.path.expanduser(folder)) + os.sep for folder in folders if not os.path.isdir(os.path.expanduser(folder))]
    for path, entry in known.items():
        if path not in fresh and any(path.startswith(folder) for folder in gone):
            fresh[path] = entry
    if fresh != known:
        write_whole(store, json.dumps(fresh).encode())
    sweep(os.path.join(cache, "thumbs"), {entry["k"] + ".jpg" for entry in fresh.values()})
    say(kind="done", count=len(listing) - failed, failed=failed, ffmpeg=has_ffmpeg, matugen=has_matugen)


def sweep(folder, keep):
    """Thumbnails of files that are gone."""
    try:
        for entry in os.scandir(folder):
            if entry.name not in keep and time.time() - entry.stat().st_mtime > 60:
                os.unlink(entry.path)
    except OSError:
        pass


def still(path, cache):
    """One large frame of a video, for the picture behind the cards."""
    target = os.path.join(cache, "stills", key_of(path, os.stat(path)) + ".jpg")
    if not os.path.isfile(target):
        os.makedirs(os.path.dirname(target), exist_ok=True)
        draft = target + ".part.jpg"
        after = ["-map", "0:v:0", "-frames:v", "1", "-vf", "scale='min(%d,iw)':-2" % STILL_WIDTH, "-pix_fmt", "yuvj420p", "-q:v", "3", draft]
        for before in (["-ss", "1"], []):
            if ffmpeg(before, path, after).returncode == 0 and os.path.isfile(draft):
                os.replace(draft, target)
                break
        else:
            raise Failure("unreadable", path)
    os.utime(target)
    trim(os.path.dirname(target), 80, target)
    say(file=target)


def schemes(picture, cache):
    """The same picture in every scheme matugen knows, to choose from."""
    if not shutil.which("matugen"):
        raise Failure("no_matugen")
    with concurrent.futures.ThreadPoolExecutor(3) as pool:
        found = dict(zip(SCHEMES, pool.map(lambda scheme: palette(picture, cache, scheme), SCHEMES)))
    found = {name: colours for name, colours in found.items() if colours}
    if not found:
        raise Failure("unreadable", picture)
    say(schemes=found)


def themes(folders):
    """The themes in each folder, by name. A file that is not a theme is left out."""
    answer = []
    for folder in folders:
        found = []
        try:
            names = sorted((name for name in os.listdir(folder) if name.endswith(".json")), key=str.lower)
        except OSError:
            names = []
        for name in names:
            try:
                with open(os.path.join(folder, name), encoding="utf-8") as file:
                    theme = json.load(file)
                colours = {key: value for key, value in theme["colors"].items() if re.fullmatch("#[0-9a-fA-F]{6}", str(value))}
            except (OSError, ValueError, KeyError, TypeError, AttributeError):
                continue
            if {"base", "text", "mauve"} <= colours.keys():
                found.append({"name": str(theme.get("name") or name[:-5]), "colors": colours})
        answer.append(found)
    say(themes=answer)


# Downloads


def trim(folder, limit, keep):
    """Deletes the files that were not used for the longest time until the rest fits into limit MB."""
    files = []
    for entry in os.scandir(folder):
        if entry.is_file(follow_symlinks=False) and not entry.name.startswith("."):
            facts = entry.stat()
            files.append((facts.st_mtime, facts.st_size, entry.path))
    total = sum(size for _, size, _ in files)
    for _, size, path in sorted(files):
        if total <= limit * 1024 * 1024:
            break
        if path != keep:
            os.unlink(path)
            total -= size


def kind_of(head):
    if head.startswith(b"\xff\xd8\xff"):
        return ".jpg"
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"
    if head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return ".webp"
    return None


def allowed(url):
    parts = urllib.parse.urlsplit(url)
    host = parts.hostname or ""
    other = os.environ.get("COBRA_WALLHAVEN", "")  # another server, for testing
    if other and url.startswith(other.rstrip("/") + "/"):
        return True
    return parts.scheme == "https" and (host == "wallhaven.cc" or host.endswith(".wallhaven.cc"))


class StayThere(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        if not allowed(newurl):
            raise Failure("bad_address", newurl)
        return super().redirect_request(req, fp, code, msg, headers, newurl)


def fetch(url, target, cache, limit):
    if not allowed(url):
        raise Failure("bad_address", url)
    name = os.path.basename(urllib.parse.urlsplit(url).path)
    if not re.fullmatch(r"[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)", name):
        raise Failure("bad_address", url)
    if not target:
        target = os.path.join(cache, name)
    if os.path.isfile(target) and os.path.getsize(target) > 0:
        if cache:
            os.utime(target)
        say(file=target, new=False)
        return
    folder = os.path.dirname(os.path.abspath(target))
    try:
        os.makedirs(folder, exist_ok=True)
        handle, draft = tempfile.mkstemp(prefix=".cobra-", dir=folder)
    except OSError as problem:
        raise Failure("write_failed", str(problem)) from None
    try:
        request = urllib.request.Request(url, headers={"User-Agent": AGENT})
        with os.fdopen(handle, "wb") as file, urllib.request.build_opener(StayThere).open(request, timeout=20) as answer:
            head = answer.read(16)
            if kind_of(head) is None:
                raise Failure("not_a_picture", url)
            file.write(head)
            size = len(head)
            while part := answer.read(1 << 16):
                size += len(part)
                if size > MOST_BYTES:
                    raise Failure("too_large", url)
                file.write(part)
            wanted = answer.headers.get("Content-Length")
            if wanted and wanted.isdigit() and int(wanted) != size:
                raise Failure("offline", "the download stopped early")
        os.chmod(draft, 0o644)
        os.replace(draft, target)
    except urllib.error.HTTPError as problem:
        raise Failure("gone" if problem.code == 404 else "offline", str(problem)) from None
    except urllib.error.URLError as problem:
        raise Failure("offline", str(problem.reason)) from None
    except OSError as problem:
        raise Failure("write_failed" if problem.errno in (13, 28, 30) else "offline", str(problem)) from None
    finally:
        if os.path.exists(draft):
            os.unlink(draft)
    if cache:
        trim(cache, limit, target)
    say(file=target, new=True)


# Commands of the user


def fill_in(command):
    """Turns {path} and {output} into $1 and $2 of the script, whatever quotes they are in.

    The names of files never become part of the script itself, so a file called $(reboot).jpg is only a file.
    """
    places = {"{path}": "1", "{output}": "2"}
    out = []
    quote = ""
    at = 0
    while at < len(command):
        for name, number in places.items():
            if command.startswith(name, at):
                out.append({"": '"${%s}"', '"': "${%s}", "'": "'\"${%s}\"'"}[quote] % number)
                at += len(name)
                break
        else:
            letter = command[at]
            if letter == "\\" and quote != "'" and at + 1 < len(command):
                out.append(command[at:at + 2])
                at += 2
                continue
            if letter in "\"'" and quote in ("", letter):
                quote = "" if quote else letter
            out.append(letter)
            at += 1
    return "".join(out)


def run(command, path, outputs, patience=4.0):
    """Starts the command once for every output. One that keeps running, such as mpvpaper, is left alone."""
    script = fill_in(command)
    started = []
    for output in outputs if "{output}" in command else outputs[:1]:
        log = tempfile.TemporaryFile()
        started.append((subprocess.Popen(["sh", "-c", script, "cobra", path, output], stdin=subprocess.DEVNULL,
                                         stdout=log, stderr=log, start_new_session=True), log))
    end = time.monotonic() + patience
    for process, log in started:
        try:
            code = process.wait(max(0.05, end - time.monotonic()))
        except subprocess.TimeoutExpired:
            continue
        if code != 0:
            log.seek(0)
            lines = log.read()[-4000:].decode("utf-8", "replace").strip().splitlines()
            raise Failure("command_failed", lines[-1] if lines else "exit code %d" % code)
    say(ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    jobs = parser.add_subparsers(dest="job", required=True)
    job = jobs.add_parser("index")
    job.add_argument("--cache", required=True)
    job.add_argument("--flat", action="store_true")
    job.add_argument("folders", nargs="+")
    for name in ("still", "schemes"):
        job = jobs.add_parser(name)
        job.add_argument("--cache", required=True)
        job.add_argument("file")
    job = jobs.add_parser("themes")
    job.add_argument("folders", nargs="+")
    job = jobs.add_parser("fetch")
    job.add_argument("--to", default="")
    job.add_argument("--cache", default="")
    job.add_argument("--limit", type=int, default=300)
    job.add_argument("url")
    job = jobs.add_parser("run")
    job.add_argument("--path", required=True)
    job.add_argument("--output", action="append", required=True)
    job.add_argument("command")
    args = parser.parse_args()
    try:
        if args.job == "index":
            try:
                os.nice(10)
            except OSError:
                pass
            index(args.folders, args.cache, not args.flat)
        elif args.job == "still":
            still(args.file, args.cache)
        elif args.job == "schemes":
            schemes(args.file, args.cache)
        elif args.job == "themes":
            themes(args.folders)
        elif args.job == "fetch":
            if not args.to and not args.cache:
                parser.error("fetch needs --to or --cache")
            fetch(args.url, args.to, args.cache, args.limit)
        else:
            run(args.command, args.path, args.output)
    except Failure as problem:
        say(error=problem.code, detail=problem.detail)
        return 1
    except OSError as problem:
        say(error="write_failed", detail=str(problem))
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
