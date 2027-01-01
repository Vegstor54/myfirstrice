#!/usr/bin/env python3
"""Toggle a supervised wf-recorder session; settings are shared with Quickshell."""

import argparse
import fcntl
import html
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
from collections import deque
from contextlib import contextmanager
from dataclasses import dataclass


def config_path():
    return Path(os.environ.get("XDG_CONFIG_HOME", str(Path.home() / ".config"))) / "quickshell/settings.json"


def runtime_dir():
    base = Path(os.environ.get("XDG_RUNTIME_DIR", f"/tmp/myfirstrice-{os.getuid()}"))
    directory = base / "myfirstrice-recorder"
    directory.mkdir(parents=True, exist_ok=True, mode=0o700)
    if directory.is_symlink() or directory.stat().st_uid != os.getuid():
        raise RuntimeError("Небезопасный каталог состояния записи")
    directory.chmod(0o700)
    return directory


def run(command, timeout=12):
    return subprocess.run(command, capture_output=True, text=True, timeout=timeout, check=False)


def videos_directory():
    value = os.environ.get("XDG_VIDEOS_DIR", "")
    if shutil.which("xdg-user-dir"):
        try:
            result = run(["xdg-user-dir", "VIDEOS"], timeout=3)
            if result.returncode == 0:
                value = result.stdout.strip()
        except (OSError, subprocess.TimeoutExpired):
            pass
    path = Path(value).expanduser() if value else None
    if path is None or not path.is_absolute() or path == Path.home():
        path = next((Path.home() / name for name in ("Videos", "Видео")
                     if (Path.home() / name).is_dir()), Path.home() / "Videos")
    return path / "Recordings"


def settings_mode():
    try:
        mode = json.loads(config_path().read_text()).get("recordingMode", "auto")
    except (OSError, ValueError, AttributeError):
        mode = "auto"
    return mode if mode in ("auto", "cpu", "gpu") else "auto"


def notify(title, body, error=False):
    if shutil.which("notify-send"):
        try:
            run(["notify-send", "-a", "Запись экрана", "-i", "media-record",
                 "-u", "critical" if error else "normal", title, html.escape(body)], timeout=3)
        except (OSError, subprocess.TimeoutExpired):
            pass


def read_state(directory):
    try:
        value = json.loads((directory / "state.json").read_text())
        return value if isinstance(value, dict) else {}
    except (OSError, ValueError):
        return {}


def write_state(directory, **state):
    state["updatedAt"] = time.time()
    temporary = directory / f"state-{os.getpid()}.tmp"
    temporary.write_text(json.dumps(state, ensure_ascii=False))
    temporary.replace(directory / "state.json")


@contextmanager
def session_lock(directory):
    with (directory / "session.lock").open("a+") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
            acquired = True
        except BlockingIOError:
            acquired = False
        yield lock, acquired


def status(directory):
    with session_lock(directory) as (_, acquired):
        state = read_state(directory)
        if acquired and state.get("state") in ("starting", "recording", "stopping"):
            state.update(state="error", message="Процесс записи прерван. Проверьте последний файл.")
        elif not acquired and state.get("state") not in ("starting", "recording", "stopping"):
            state = {"state": "starting", "message": "Подготовка записи…"}
    state.setdefault("state", "idle")
    state["directory"] = str(videos_directory())
    return state


@dataclass(frozen=True)
class Encoder:
    codec: str
    label: str
    device: str = ""

    def probe_command(self, width, height):
        command = ["ffmpeg", "-hide_banner", "-loglevel", "error"]
        if self.device:
            command += ["-vaapi_device", self.device]
        command += ["-f", "lavfi", "-i", f"color=size={width}x{height}:rate=30",
                    "-vf", "format=nv12,hwupload" if self.device else "format=yuv420p",
                    "-frames:v", "3", "-c:v", self.codec]
        if self.codec == "libx264":
            command += ["-preset", "veryfast"]
        elif self.codec == "h264_nvenc":
            command += ["-preset", "fast"]
        command += ["-bf", "0", "-f", "null", "-"]
        return command

    def recorder_command(self, output, monitor):
        command = ["wf-recorder", "-o", monitor, "-f", str(output), "-c", self.codec,
                   "-r", "30", "-D", "-b", "0", "-x", "yuv420p"]
        if self.device:
            command += ["-d", self.device, "-F", "scale_vaapi=format=nv12"]
        else:
            command += ["--no-dmabuf", "-F", "scale=trunc(iw/2)*2:trunc(ih/2)*2"]
        if self.codec == "libx264":
            command += ["-p", "preset=veryfast", "-p", "crf=23", "-p", "tune=zerolatency"]
        elif self.codec == "h264_nvenc":
            command += ["-p", "preset=fast", "-p", "cq=23"]
        return command


def encoders(mode):
    cpu = Encoder("libx264", "CPU · H.264 (libx264)")
    if mode == "cpu":
        return [cpu]
    result = [Encoder("h264_nvenc", "GPU NVIDIA · H.264 (NVENC)")]
    for device in sorted(Path("/dev/dri").glob("renderD*")):
        try:
            vendor = (Path("/sys/class/drm") / device.name / "device/vendor").read_text().strip()
        except OSError:
            vendor = ""
        name = {"0x1002": "AMD", "0x8086": "Intel", "0x10de": "NVIDIA"}.get(vendor, "")
        result.append(Encoder("h264_vaapi", f"GPU {name} · H.264 (VA-API, {device.name})", str(device)))
    if mode == "auto":
        result.append(cpu)
    return result


def focused_monitor():
    result = run(["hyprctl", "-j", "monitors"], timeout=3)
    monitors = json.loads(result.stdout)
    monitor = next((m for m in monitors if m.get("focused") and not m.get("disabled")), None)
    if not monitor:
        raise RuntimeError("Не найден монитор с фокусом")
    return monitor["name"], max(2, monitor["width"] // 2 * 2), max(2, monitor["height"] // 2 * 2)


def valid_video(path):
    if not path.exists() or path.stat().st_size == 0:
        return False
    try:
        result = run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
                      "stream=codec_name,duration", "-of", "json", str(path)])
        streams = json.loads(result.stdout).get("streams", [])
        return result.returncode == 0 and bool(streams) and streams[0].get("codec_name") == "h264"
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return False


def output_started(path):
    try:
        with path.open("rb") as stream:
            header = stream.read(48)
        return len(header) >= 48 and header[4:8] == b"ftyp"
    except OSError:
        return False


def stop_child(process):
    if process.poll() is None:
        process.send_signal(signal.SIGINT)
        try:
            process.wait(timeout=20)
        except subprocess.TimeoutExpired:
            process.terminate()
            try:
                process.wait(timeout=3)
            except subprocess.TimeoutExpired:
                process.kill()
                process.wait()


def collect_output(pipe, lines):
    try:
        for line in pipe:
            lines.append(line.rstrip())
    finally:
        pipe.close()


def record(directory, mode):
    stopped = threading.Event()
    signal.signal(signal.SIGTERM, lambda *_: stopped.set())
    signal.signal(signal.SIGINT, lambda *_: stopped.set())
    stop_file = directory / "stop"
    state = {"state": "starting", "mode": mode, "message": "Проверка кодировщиков…"}
    process = None
    output = None
    errors = []
    try:
        write_state(directory, **state)
        # Allow the menu close animation to finish before capturing its monitor.
        time.sleep(0.35)
        missing = [name for name in ("wf-recorder", "ffmpeg", "ffprobe", "hyprctl") if not shutil.which(name)]
        if missing:
            raise RuntimeError("Не установлены: " + ", ".join(missing))
        monitor, width, height = focused_monitor()
        destination = videos_directory()
        destination.mkdir(parents=True, exist_ok=True)
        for encoder in encoders(mode):
            if stopped.is_set() or stop_file.exists():
                break
            try:
                probe = run(encoder.probe_command(width, height))
                if probe.returncode:
                    errors.append(encoder.label + ": " + probe.stderr[-2000:])
                    continue
            except subprocess.TimeoutExpired:
                errors.append(encoder.label + ": превышено время проверки")
                continue
            if stopped.is_set() or stop_file.exists():
                break
            prefix = time.strftime("recording_%Y-%m-%d_%H-%M-%S_")
            fd, name = tempfile.mkstemp(prefix=prefix, suffix=".mp4", dir=destination)
            os.close(fd)
            output = Path(name)
            # mkstemp reserves a unique private file; -y only replaces this reservation.
            command = encoder.recorder_command(output, monitor) + ["-y"]
            lines = deque(maxlen=100)
            process = subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                       text=True, errors="replace", stdin=subprocess.DEVNULL)
            reader = threading.Thread(target=collect_output, args=(process.stdout, lines), daemon=True)
            reader.start()
            state.update(backend=encoder.label, codec=encoder.codec, file=str(output), pid=process.pid)
            write_state(directory, **state)
            begin = time.monotonic()
            started = False
            while process.poll() is None and time.monotonic() - begin < 12:
                if stopped.is_set() or stop_file.exists():
                    break
                if time.monotonic() - begin >= 1 and output_started(output):
                    started = True
                    break
                time.sleep(0.1)
            if not started:
                stop_child(process)
                reader.join(timeout=2)
                errors.append(encoder.label + ":\n" + "\n".join(lines))
                if stopped.is_set() or stop_file.exists():
                    if valid_video(output):
                        state.update(state="idle", message="Запись сохранена")
                        write_state(directory, **state)
                        notify("Запись экрана сохранена", str(output))
                        return 0
                    output.unlink(missing_ok=True)
                    break
                output.unlink(missing_ok=True)
                process = None
                continue
            fallback = mode == "auto" and encoder.codec == "libx264"
            message = encoder.label + (" · Аппаратное кодирование недоступно" if fallback else "")
            state.update(state="recording", message="Идёт запись", startedAt=time.time())
            write_state(directory, **state)
            notify("Запись экрана началась", message)
            while process.poll() is None and not stopped.is_set() and not stop_file.exists():
                time.sleep(0.15)
            requested = stopped.is_set() or stop_file.exists()
            state.update(state="stopping", message="Завершение MP4…")
            write_state(directory, **state)
            stop_child(process)
            reader.join(timeout=2)
            if valid_video(output):
                state.update(state="idle", message="Запись сохранена" if requested else "Запись неожиданно завершилась; файл сохранён")
                write_state(directory, **state)
                notify("Запись экрана сохранена" if requested else "Запись экрана прервана",
                       str(output), error=not requested)
                return 0 if requested else 1
            errors.append("\n".join(lines))
            raise RuntimeError("Не удалось корректно завершить MP4. Проверьте файл: " + str(output))
        if stopped.is_set() or stop_file.exists():
            write_state(directory, state="idle", message="Запуск записи отменён")
            notify("Запись экрана", "Запуск записи отменён")
            return 0
        raise RuntimeError("Аппаратное кодирование недоступно. Выберите CPU или Авто." if mode == "gpu"
                           else "Не удалось запустить кодирование H.264")
    except (OSError, ValueError, KeyError, RuntimeError, subprocess.SubprocessError) as error:
        if process is not None:
            stop_child(process)
        detail = str(error)
        (directory / "last-error.log").write_text(detail + "\n" + "\n\n".join(errors))
        state.update(state="error", message=detail)
        write_state(directory, **state)
        notify("Ошибка записи экрана", detail, error=True)
        return 1
    finally:
        if process is not None:
            stop_child(process)
        stop_file.unlink(missing_ok=True)


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("toggle", "start", "stop", "status", "worker"), nargs="?", default="toggle")
    parser.add_argument("--mode", choices=("auto", "cpu", "gpu"))
    parser.add_argument("--lock-fd", type=int, help=argparse.SUPPRESS)
    args = parser.parse_args(argv)
    directory = runtime_dir()
    if args.action == "status":
        print(json.dumps(status(directory), ensure_ascii=False))
        return 0
    if args.action == "worker":
        if args.lock_fd is None:
            parser.error("worker requires an inherited lock")
        try:
            return record(directory, args.mode or settings_mode())
        finally:
            os.close(args.lock_fd)
    with session_lock(directory) as (lock, acquired):
        if not acquired:
            if args.action != "start":
                (directory / "stop").touch(mode=0o600)
            return 0
        if args.action == "stop":
            return 0
        (directory / "stop").unlink(missing_ok=True)
        write_state(directory, state="starting", message="Подготовка записи…")
        try:
            subprocess.Popen([sys.executable, str(Path(__file__).resolve()), "worker", "--mode",
                              args.mode or settings_mode(), "--lock-fd", str(lock.fileno())],
                             pass_fds=(lock.fileno(),), start_new_session=True,
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except OSError as error:
            write_state(directory, state="error", message=str(error))
            notify("Ошибка записи экрана", str(error), error=True)
            return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
