#!/usr/bin/env python3
import json
import os
import pathlib
import subprocess
import sys
import urllib.parse

HOME = pathlib.Path.home()
CACHE = HOME / ".cache"
FAVORITES = CACHE / "wallpaper-favorites.json"
CURRENT_VIDEO = CACHE / "current-live-wallpaper"
VIDEO_FRAME = CACHE / "live-wallpaper-frame.jpg"


def wallpaper_dir():
    try:
        pictures = subprocess.check_output(["xdg-user-dir", "PICTURES"], text=True, stderr=subprocess.DEVNULL).strip()
    except (FileNotFoundError, subprocess.CalledProcessError):
        pictures = ""
    if not pictures or pictures == str(HOME):
        pictures = str(HOME / "Изображения")
    return pathlib.Path(pictures) / "Обои"


def favorites():
    try:
        values = json.loads(FAVORITES.read_text(encoding="utf-8"))
        return set(values) if isinstance(values, list) else set()
    except (OSError, ValueError):
        return set()


def list_wallpapers():
    root = wallpaper_dir()
    root.mkdir(parents=True, exist_ok=True)
    fav = favorites()
    entries = []
    try:
        paths = sorted(root.iterdir(), key=lambda p: p.name.casefold())
    except OSError:
        paths = []
    for path in paths:
        if not path.is_file() or path.is_symlink() and not path.resolve().is_file():
            continue
        kind = "video" if path.suffix.lower() == ".mp4" else "image" if path.suffix.lower() in {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".gif"} else ""
        if not kind:
            continue
        entries.append({"path": str(path), "name": path.name, "kind": kind, "favorite": str(path) in fav})
    print(json.dumps(entries, ensure_ascii=False))


def thumbnail(path):
    source = pathlib.Path(path)
    if not source.is_file():
        raise SystemExit(1)
    key = f"{source.resolve()}:{source.stat().st_mtime_ns}:{source.stat().st_size}".encode("utf-8")
    name = __import__("hashlib").sha256(key).hexdigest() + ".jpg"
    target = CACHE / "wallpaper-thumbnails" / name
    if not target.is_file():
        target.parent.mkdir(parents=True, exist_ok=True)
        result = subprocess.run(["ffmpeg", "-y", "-ss", "1", "-i", str(source), "-frames:v", "1", "-vf", "scale=480:-2", str(target)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if result.returncode:
            result = subprocess.run(["ffmpeg", "-y", "-i", str(source), "-frames:v", "1", "-vf", "scale=480:-2", str(target)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if result.returncode:
            target.unlink(missing_ok=True)
            raise SystemExit(1)
    print(target)


def toggle(path):
    values = favorites()
    if path in values:
        values.remove(path)
    else:
        values.add(path)
    CACHE.mkdir(parents=True, exist_ok=True)
    FAVORITES.write_text(json.dumps(sorted(values), ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    list_wallpapers()


def apply(path):
    source = pathlib.Path(path)
    if not source.is_file():
        raise SystemExit("Файл обоев не найден: " + path)
    sync = HOME / ".config/matugen/wallpaper-sync.sh"
    if source.suffix.lower() != ".mp4":
        CURRENT_VIDEO.unlink(missing_ok=True)
        subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        result = subprocess.run(["bash", str(sync), str(source)])
        raise SystemExit(result.returncode)

    for executable in ("ffmpeg", "mpvpaper"):
        if not shutil_which(executable):
            raise SystemExit("Для живых обоев нужен пакет " + executable)
    CACHE.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(["ffmpeg", "-y", "-ss", "1", "-i", str(source), "-frames:v", "1", "-vf", "scale=1600:-2", str(VIDEO_FRAME)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if result.returncode:
        result = subprocess.run(["ffmpeg", "-y", "-i", str(source), "-frames:v", "1", "-vf", "scale=1600:-2", str(VIDEO_FRAME)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    if result.returncode:
        raise SystemExit("Не удалось прочитать кадр видео через ffmpeg")
    themed = subprocess.run(["bash", str(sync), str(VIDEO_FRAME)])
    if themed.returncode:
        raise SystemExit(themed.returncode)
    CURRENT_VIDEO.write_text(str(source) + "\n", encoding="utf-8")
    subprocess.run(["pkill", "-x", "mpvpaper"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    proc = subprocess.Popen(["mpvpaper", "-o", "no-audio loop-file=inf", "*", str(source)], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    raise SystemExit(0 if proc.poll() is None else 1)


def shutil_which(name):
    from shutil import which
    return which(name) is not None


if len(sys.argv) == 1 or sys.argv[1] == "list":
    list_wallpapers()
elif sys.argv[1] == "toggle" and len(sys.argv) == 3:
    toggle(sys.argv[2])
elif sys.argv[1] == "thumbnail" and len(sys.argv) == 3:
    thumbnail(sys.argv[2])
elif sys.argv[1] == "apply" and len(sys.argv) == 3:
    apply(sys.argv[2])
else:
    raise SystemExit("Usage: wallpaper-gallery.py [list|toggle PATH|thumbnail PATH|apply PATH]")
