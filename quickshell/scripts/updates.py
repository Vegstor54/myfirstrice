#!/usr/bin/env python3
"""Safe update checker and updater for the rice and Arch packages.

The checker never installs packages. Rice updates are fast-forward only and refuse
any repository state that could overwrite local work. System updates are intended
to be launched in the user's terminal so pacman can ask its normal questions.
"""
from __future__ import annotations

import argparse
import curses
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path
from typing import Any

try:
    import fcntl
except ImportError:  # pragma: no cover - only relevant outside Linux
    fcntl = None

ROOT = Path(__file__).resolve().parents[2]
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "myfirstrice" / "updates.json"
LOCK = CACHE.with_suffix(".lock")
TIMEOUT = 30


def run(command: list[str], *, cwd: Path | None = None, timeout: int = TIMEOUT,
        interactive: bool = False) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env["GIT_TERMINAL_PROMPT"] = "0"
    env["GIT_SSH_COMMAND"] = "ssh -oBatchMode=yes -oConnectTimeout=10"
    kwargs: dict[str, Any] = {"cwd": cwd, "env": env, "text": True}
    if interactive:
        kwargs["stdin"] = None
        kwargs["stdout"] = None
        kwargs["stderr"] = None
    else:
        kwargs["capture_output"] = True
    return subprocess.run(command, timeout=timeout, **kwargs)


def output(result: subprocess.CompletedProcess[str]) -> str:
    return (result.stdout or result.stderr or "").strip()


def error_text(exc: BaseException) -> str:
    if isinstance(exc, subprocess.TimeoutExpired):
        return "Проверка превысила время ожидания"
    if isinstance(exc, FileNotFoundError):
        return f"Не найдено: {exc.filename}"
    return str(exc) or "Неизвестная ошибка"


def empty_result() -> dict[str, Any]:
    return {
        "checkedAt": int(time.time()),
        "rice": {"available": 0, "current": "", "message": "Проверка ещё не запускалась", "error": False, "blocked": False},
        "system": {"available": None, "official": None, "aur": None, "message": "Проверка ещё не запускалась", "error": False},
    }


def write_cache(data: dict[str, Any]) -> None:
    CACHE.parent.mkdir(parents=True, exist_ok=True)
    temporary = CACHE.with_name(CACHE.name + f".{os.getpid()}.tmp")
    temporary.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    os.replace(temporary, CACHE)


def with_lock():
    class Lock:
        file = None

        def __enter__(self):
            LOCK.parent.mkdir(parents=True, exist_ok=True)
            self.file = LOCK.open("w")
            if fcntl is not None:
                try:
                    fcntl.flock(self.file.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                except BlockingIOError:
                    self.file.close()
                    raise RuntimeError("Уже выполняется другая проверка или обновление")
            return self

        def __exit__(self, *_):
            if self.file:
                if fcntl is not None:
                    fcntl.flock(self.file.fileno(), fcntl.LOCK_UN)
                self.file.close()

    return Lock()


def git(*args: str, timeout: int = TIMEOUT) -> subprocess.CompletedProcess[str]:
    return run(["git", *args], cwd=ROOT, timeout=timeout)


def git_info() -> tuple[dict[str, Any], str | None]:
    rice = {"available": 0, "current": "", "message": "", "error": False, "blocked": False}
    if not (ROOT / ".git").exists():
        rice.update(message="Папка райса не является Git-репозиторием", error=True, blocked=True)
        return rice, None
    try:
        head = git("symbolic-ref", "--quiet", "--short", "HEAD")
        if head.returncode != 0:
            rice.update(message="Обновление заблокировано: сейчас detached HEAD", error=True, blocked=True)
            return rice, None
        branch = head.stdout.strip()
        current = git("rev-parse", "HEAD").stdout.strip()
        rice["current"] = current[:10]
        upstream = git("rev-parse", "--abbrev-ref", "--symbolic-full-name", "@{upstream}")
        if upstream.returncode != 0 or not upstream.stdout.strip():
            rice.update(message="Для райса не настроена upstream-ветка", error=True, blocked=True)
            return rice, None
        upstream_ref = upstream.stdout.strip()
        if upstream_ref.startswith("refs/remotes/"):
            remote_ref = upstream_ref.removeprefix("refs/remotes/")
        else:
            remote_ref = upstream_ref
        if not remote_ref or "/" not in remote_ref or any(x in remote_ref for x in ("..", " ", "\t")):
            rice.update(message="Некорректная upstream-ветка", error=True, blocked=True)
            return rice, None
        remote, remote_branch = remote_ref.split("/", 1)
        if not remote or not remote_branch:
            rice.update(message="Некорректная upstream-ветка", error=True, blocked=True)
            return rice, None
        upstream_ref = "refs/remotes/" + remote_ref
        dirty = git("status", "--porcelain", "--untracked-files=all")
        is_dirty = bool(dirty.stdout.strip())
        fetch = git("fetch", "--quiet", remote, remote_branch)
        if fetch.returncode != 0:
            rice.update(message="Не удалось проверить GitHub: " + (output(fetch) or "ошибка сети"), error=True)
            if is_dirty:
                rice["blocked"] = True
            return rice, remote_ref
        counts = git("rev-list", "--left-right", "--count", "HEAD..." + upstream_ref)
        if counts.returncode != 0:
            rice.update(message="Не удалось сравнить версии райса", error=True)
            return rice, remote_ref
        left, right = (counts.stdout.strip().split() + ["0", "0"])[:2]
        ahead, behind = int(left), int(right)
        rice["available"] = behind
        if ahead and behind:
            rice.update(message="Ветки разошлись; обновление заблокировано", error=True, blocked=True)
        elif ahead:
            rice.update(message="Есть локальные коммиты; fast-forward невозможен", blocked=True)
        elif behind and is_dirty:
            rice.update(message="Доступны обновления, но есть локальные изменения", blocked=True)
        elif behind:
            rice["message"] = f"Доступно обновлений: {behind}"
        elif is_dirty:
            rice["message"] = "Райс актуален; есть локальные изменения"
        else:
            rice["message"] = "Райс актуален"
        return rice, remote_ref
    except (OSError, subprocess.SubprocessError, ValueError) as exc:
        rice.update(message=error_text(exc), error=True)
        return rice, None


def package_info() -> dict[str, Any]:
    system = {"available": None, "official": None, "aur": None, "message": "", "error": False}
    official_tool = shutil.which("checkupdates")
    if not official_tool:
        system["message"] = "Не найден checkupdates (установи пакет pacman-contrib)"
        system["error"] = True
    else:
        try:
            result = run([official_tool], timeout=60)
            if result.returncode in (0, 2):
                lines = [line for line in result.stdout.splitlines() if line.strip()]
                system["official"] = len(lines)
            else:
                system["message"] = "checkupdates завершился с ошибкой: " + (output(result) or str(result.returncode))
                system["error"] = True
        except (OSError, subprocess.SubprocessError) as exc:
            system["message"] = error_text(exc)
            system["error"] = True

    helper = shutil.which("yay") or shutil.which("paru")
    if not helper:
        if system["message"]:
            system["message"] += "; "
        system["message"] += "AUR: не найден yay или paru"
        system["error"] = True
    else:
        try:
            result = run([helper, "-Qua"], timeout=60)
            if result.returncode == 0:
                system["aur"] = len([line for line in result.stdout.splitlines() if line.strip()])
            elif (Path(helper).name == "yay" and result.returncode == 1
                  and not result.stdout.strip() and not result.stderr.strip()):
                # yay uses a silent exit code 1 when there are no upgrades.
                system["aur"] = 0
            else:
                if system["message"]:
                    system["message"] += "; "
                system["message"] += "AUR-проверка завершилась с ошибкой: " + (output(result) or str(result.returncode))
                system["error"] = True
        except (OSError, subprocess.SubprocessError) as exc:
            system["message"] += "; AUR: " + error_text(exc)
            system["error"] = True
    if system["official"] is not None and system["aur"] is not None:
        system["available"] = system["official"] + system["aur"]
    if not system["message"]:
        system["message"] = (f"Доступно обновлений пакетов: {system['available']}"
                             if system["available"] else "Пакеты актуальны")
    return system


def check() -> dict[str, Any]:
    rice, _ = git_info()
    system = package_info()
    return {"checkedAt": int(time.time()), "rice": rice, "system": system}


def update_rice() -> tuple[bool, str]:
    stash_ref = None
    if worktree_dirty():
        stash_ref, stash_error = stash_local_changes()
        if stash_error:
            return False, stash_error

    ok = False
    message = "Обновление райса сейчас невозможно"
    try:
        rice, upstream = git_info()
        if rice["error"] or rice["blocked"] or not upstream or not rice["available"]:
            message = rice["message"] or "Обновление райса сейчас невозможно"
        else:
            # git_info verified a clean, behind-only repository. ff-only cannot overwrite local commits.
            result = git("merge", "--ff-only", upstream)
            if result.returncode != 0:
                message = "Обновление райса не выполнено: " + (output(result) or "fast-forward невозможен")
            else:
                ok = True
                message = "Райс обновлён"
    finally:
        if stash_ref:
            restored, restore_error = restore_stash(stash_ref)
            if restore_error:
                if not restored:
                    ok = False
                message = (message + "; " + restore_error) if message else restore_error

    return ok, message


def worktree_dirty() -> bool:
    result = git("status", "--porcelain", "--untracked-files=all")
    if result.returncode != 0:
        raise RuntimeError("Не удалось проверить локальные изменения")
    return bool(result.stdout.strip())


def stash_local_changes() -> tuple[str | None, str | None]:
    marker = f"myfirstrice-auto-update-{os.getpid()}-{int(time.time())}"
    result = git("stash", "push", "--include-untracked", "--message", marker)
    if result.returncode != 0:
        return None, "Не удалось временно сохранить локальные изменения: " + (output(result) or "ошибка Git")

    listed = git("stash", "list", "--format=%gd%x09%gs")
    for line in listed.stdout.splitlines():
        reference, _, description = line.partition("\t")
        if marker in description:
            return reference, None
    return None, "Git сохранил локальные изменения, но их не удалось найти в stash"


def restore_stash(reference: str) -> tuple[bool, str]:
    result = git("stash", "apply", "--index", reference)
    if result.returncode != 0:
        return False, "Локальные изменения не удалось вернуть без конфликта. Они сохранены в Git stash"
    dropped = git("stash", "drop", reference)
    if dropped.returncode != 0:
        return True, "Локальные изменения возвращены; временный stash нужно удалить вручную"
    return True, ""


UPDATE_LOGO = (
    r" ____  ___ ____ _____ ",
    r"|  _ \|_ _/ ___| ____|",
    r"| |_) || | |   |  _|  ",
    r"|  _ < | | |___| |___ ",
    r"|_| \_\___\____|_____|",
)


def update_menu(screen) -> bool:
    screen.keypad(True)
    try:
        curses.curs_set(0)
    except curses.error:
        pass
    accent = curses.A_BOLD
    if curses.has_colors():
        curses.start_color()
        try:
            curses.use_default_colors()
            background = -1
        except curses.error:
            background = curses.COLOR_BLACK
        curses.init_pair(1, curses.COLOR_CYAN, background)
        accent |= curses.color_pair(1)
    selected = 1
    while True:
        screen.erase()
        height, width = screen.getmaxyx()

        def line(row: int, text: str, style: int = 0) -> None:
            if not 0 <= row < height or width < 2:
                return
            visible = text[:width - 1]
            column = max(0, (width - len(visible)) // 2)
            try:
                screen.addstr(row, column, visible, style)
            except curses.error:
                pass

        if height < 12 or width < 28:
            line(0, "Увеличь окно терминала", accent)
            line(2, "Esc — отменить")
        else:
            logo = UPDATE_LOGO if height >= 17 else ()
            top = max(0, (height - (len(logo) + 12)) // 2)
            for offset, text in enumerate(logo):
                line(top + offset, text, accent)
            row = top + len(logo)
            line(row + 1, "VGST54OS / SYSTEM UPDATE", accent)
            line(row + 3, "Обновить системные пакеты?", curses.A_BOLD)
            line(row + 4, "Официальные репозитории + AUR", curses.A_DIM)
            for index, label in enumerate(("Да, обновить", "Нет, выйти")):
                active = index == selected
                line(row + 6 + index, ("> " if active else "  ") + label + "  ",
                     (accent | curses.A_REVERSE) if active else curses.A_NORMAL)
            line(row + 9, "↑/↓ — выбор   Enter — подтвердить", curses.A_DIM)
            line(row + 10, "Esc — отмена", curses.A_DIM)
        screen.refresh()
        key = screen.getch()
        if key in (27, 3, ord("q"), ord("Q")):
            return False
        if height < 12 or width < 28:
            continue
        if key in (curses.KEY_UP, curses.KEY_DOWN, curses.KEY_LEFT, curses.KEY_RIGHT, 9):
            selected = 1 - selected
        elif key in (10, 13, curses.KEY_ENTER):
            return selected == 0


def confirm_system_update() -> bool:
    try:
        return curses.wrapper(update_menu)
    except KeyboardInterrupt:
        return False


def system_update() -> int | None:
    if not sys.stdin.isatty() or not sys.stdout.isatty():
        print("Открой обновление системы в терминале.", file=sys.stderr)
        return 2
    try:
        confirmed = confirm_system_update()
    except curses.error:
        print("Не удалось открыть меню обновления. Проверь настройки TERM.", file=sys.stderr)
        return 1
    if not confirmed:
        return None
    helper = shutil.which("yay") or shutil.which("paru")
    command = [helper, "-Syu"] if helper else (["sudo", "pacman", "-Syu"] if shutil.which("sudo") else ["pacman", "-Syu"])
    try:
        result = run(command, interactive=True, timeout=3600)
        print("Обновление завершено." if result.returncode == 0 else "Обновление завершилось с ошибкой.")
        return result.returncode
    except (OSError, subprocess.SubprocessError) as exc:
        print("Ошибка: " + error_text(exc), file=sys.stderr)
        return 1
    finally:
        try:
            input("Нажми Enter, чтобы закрыть терминал…")
        except EOFError:
            pass


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(add_help=True)
    parser.add_argument("command", choices=("check", "rice", "system"))
    parser.add_argument("--auto-rice", action="store_true")
    args = parser.parse_args(argv)
    if args.command == "system":
        try:
            with with_lock():
                code = system_update()
                if code is None:
                    return 0
                if code == 0:
                    try:
                        write_cache(check())
                    except Exception:
                        pass
                return code
        except RuntimeError as exc:
            print(str(exc), file=sys.stderr)
            return 1

    try:
        with with_lock():
            if args.command == "rice" or args.auto_rice:
                ok, message = update_rice()
                data = check()
                if message and (ok or data["rice"]["message"] != message):
                    data["rice"]["message"] = message
                write_cache(data)
                print(json.dumps(data, ensure_ascii=False))
                return 0 if ok or args.command == "check" else 1
            data = check()
            write_cache(data)
            print(json.dumps(data, ensure_ascii=False))
            return 0
    except Exception as exc:
        data = empty_result()
        data["rice"].update(message=error_text(exc), error=True)
        print(json.dumps(data, ensure_ascii=False))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
