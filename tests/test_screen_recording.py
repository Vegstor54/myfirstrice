import importlib.util
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

sys.dont_write_bytecode = True
SCRIPT = Path(__file__).resolve().parents[1] / "quickshell/scripts/record-screen.py"
spec = importlib.util.spec_from_file_location("record_screen", SCRIPT)
recorder = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = recorder
spec.loader.exec_module(recorder)


class RecorderTests(unittest.TestCase):
    def test_cpu_has_no_hardware_candidates(self):
        self.assertEqual([e.codec for e in recorder.encoders("cpu")], ["libx264"])

    def test_auto_falls_back_to_cpu_but_gpu_never_does(self):
        self.assertEqual(recorder.encoders("auto")[-1].codec, "libx264")
        self.assertNotIn("libx264", [e.codec for e in recorder.encoders("gpu")])

    def test_probe_really_encodes_frames(self):
        encoder = recorder.Encoder("h264_nvenc", "GPU")
        command = encoder.probe_command(1920, 1080)
        self.assertIn("color=size=1920x1080:rate=30", command)
        self.assertIn("3", command)
        self.assertIn("h264_nvenc", command)

    def test_vaapi_probe_uploads_to_selected_device(self):
        encoder = recorder.Encoder("h264_vaapi", "GPU", "/dev/dri/renderD129")
        self.assertIn("/dev/dri/renderD129", encoder.probe_command(1920, 1080))
        self.assertIn("format=nv12,hwupload", encoder.probe_command(1920, 1080))
        self.assertIn("scale_vaapi=format=nv12", encoder.recorder_command(Path("/video.mp4"), "DP-1"))

    def test_recording_explicitly_selects_codec_and_monitor_without_audio(self):
        command = recorder.encoders("cpu")[0].recorder_command(Path("/video.mp4"), "DP-1")
        self.assertIn("libx264", command)
        self.assertIn("DP-1", command)
        self.assertNotIn("-a", command)
        self.assertIn("--no-dmabuf", command)

    def test_localized_xdg_directory(self):
        result = subprocess.CompletedProcess([], 0, "/home/test/Видео\n", "")
        with patch.object(recorder.shutil, "which", return_value="/bin/xdg-user-dir"), \
                patch.object(recorder, "run", return_value=result):
            self.assertEqual(recorder.videos_directory(), Path("/home/test/Видео/Recordings"))

    def test_custom_xdg_path_with_spaces(self):
        result = subprocess.CompletedProcess([], 0, "/media/My Disk/Movies\n", "")
        with patch.object(recorder.shutil, "which", return_value="/bin/xdg-user-dir"), \
                patch.object(recorder, "run", return_value=result):
            self.assertEqual(recorder.videos_directory(), Path("/media/My Disk/Movies/Recordings"))

    def test_unconfigured_xdg_home_uses_existing_localized_folder(self):
        with tempfile.TemporaryDirectory() as name:
            home = Path(name)
            (home / "Видео").mkdir()
            result = subprocess.CompletedProcess([], 0, str(home) + "\n", "")
            with patch.object(recorder.Path, "home", return_value=home), \
                    patch.object(recorder.shutil, "which", return_value="xdg-user-dir"), \
                    patch.object(recorder, "run", return_value=result):
                self.assertEqual(recorder.videos_directory(), home / "Видео/Recordings")

    def test_invalid_settings_default_to_auto(self):
        with tempfile.TemporaryDirectory() as name:
            settings = Path(name) / "settings.json"
            for content in ('{"recordingMode":"gpu"}', '{"recordingMode":"other"}', 'broken', '[]'):
                settings.write_text(content)
                with patch.object(recorder, "config_path", return_value=settings):
                    self.assertEqual(recorder.settings_mode(), "gpu" if '"gpu"' in content else "auto")

    def test_stale_state_does_not_claim_recording(self):
        with tempfile.TemporaryDirectory() as name, patch.object(recorder, "videos_directory", return_value=Path("/video")):
            directory = Path(name)
            recorder.write_state(directory, state="recording", pid=123)
            self.assertEqual(recorder.status(directory)["state"], "error")

    def test_mp4_header_is_required_for_start_notification(self):
        with tempfile.TemporaryDirectory() as name:
            output = Path(name) / "video.mp4"
            output.write_bytes(b"invalid" * 20)
            self.assertFalse(recorder.output_started(output))
            output.write_bytes(b"\0\0\0\x20ftyp" + b"\0" * 40)
            self.assertTrue(recorder.output_started(output))

    def test_notification_escapes_path_markup(self):
        with patch.object(recorder.shutil, "which", return_value="notify-send"), patch.object(recorder, "run") as run:
            recorder.notify("Saved", "/video/<test>&.mp4")
            self.assertEqual(run.call_args.args[0][-1], "/video/&lt;test&gt;&amp;.mp4")


FAKE = '''#!/usr/bin/env python3
import json, os, pathlib, signal, sys, time
name = pathlib.Path(sys.argv[0]).name
args = sys.argv[1:]
if name == "xdg-user-dir":
    print(os.environ["FAKE_VIDEOS"])
elif name == "hyprctl":
    print(json.dumps([dict(name="TEST-1", width=1920, height=1080, focused=True)]))
elif name == "ffmpeg":
    codec = args[args.index("-c:v") + 1]
    sys.exit(1 if codec in os.environ.get("FAIL_PROBE", "").split(",") else 0)
elif name == "ffprobe":
    print(json.dumps(dict(streams=[dict(codec_name="h264", duration="1.5")])))
elif name == "notify-send":
    with open(os.environ["FAKE_NOTIFICATIONS"], "a") as stream:
        stream.write(json.dumps(args, ensure_ascii=False) + "\\n")
elif name == "wf-recorder":
    codec = args[args.index("-c") + 1]
    if codec in os.environ.get("FAIL_CAPTURE", "").split(","):
        print("Encoder initialization failed", flush=True)
        sys.exit(1)
    output = pathlib.Path(args[args.index("-f") + 1])
    output.write_bytes(b"\\0\\0\\0\\x20ftyp" + b"\\0" * 80)
    signal.signal(signal.SIGINT, lambda *_: sys.exit(0))
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    while True:
        time.sleep(0.05)
'''


class RecorderIntegrationTests(unittest.TestCase):
    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.base = Path(self.temporary.name)
        binaries = self.base / "bin"
        binaries.mkdir()
        fake = binaries / "fake"
        fake.write_text(FAKE)
        fake.chmod(0o755)
        for command in ("wf-recorder", "ffmpeg", "ffprobe", "notify-send", "xdg-user-dir", "hyprctl"):
            (binaries / command).symlink_to(fake)
        self.runtime = self.base / "runtime"
        self.runtime.mkdir()
        self.env = dict(os.environ, PATH=str(binaries) + os.pathsep + os.environ["PATH"],
                        XDG_RUNTIME_DIR=str(self.runtime), FAKE_VIDEOS=str(self.base / "Видео"),
                        FAKE_NOTIFICATIONS=str(self.base / "notifications.jsonl"))
        self.directory = self.runtime / "myfirstrice-recorder"

    def tearDown(self):
        self.command("stop")
        self.wait_for(lambda state: state.get("state") not in ("recording", "starting", "stopping"))
        self.temporary.cleanup()

    def command(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT), *args], env=self.env,
                              capture_output=True, text=True, timeout=4, check=True)

    def wait_for(self, predicate):
        deadline = time.monotonic() + 10
        while time.monotonic() < deadline:
            try:
                state = json.loads((self.directory / "state.json").read_text())
            except (OSError, ValueError):
                state = {}
            if predicate(state):
                return state
            time.sleep(0.1)
        self.fail("Recorder state timed out: " + repr(state))

    def notifications(self):
        path = self.base / "notifications.jsonl"
        return path.read_text() if path.exists() else ""

    def test_start_stop_saved_path_and_actual_cpu_notification(self):
        self.command("start", "--mode", "cpu")
        started = self.wait_for(lambda s: s.get("state") == "recording")
        self.assertIn("CPU", started["backend"])
        self.assertEqual(Path(started["file"]).parent, self.base / "Видео/Recordings")
        self.command("toggle")
        finished = self.wait_for(lambda s: s.get("state") == "idle")
        self.assertTrue(Path(finished["file"]).exists())
        deadline = time.monotonic() + 2
        notifications = self.notifications()
        while "Запись экрана сохранена" not in notifications and time.monotonic() < deadline:
            time.sleep(0.05)
            notifications = self.notifications()
        self.assertIn("Запись экрана началась", notifications)
        self.assertIn("Запись экрана сохранена", notifications)
        self.assertIn(finished["file"], notifications)

    def test_strict_gpu_never_silently_uses_cpu(self):
        self.env["FAIL_PROBE"] = "h264_nvenc,h264_vaapi"
        self.command("start", "--mode", "gpu")
        state = self.wait_for(lambda s: s.get("state") == "error")
        self.assertIn("недоступно", state["message"])
        self.assertNotIn("Запись экрана началась", self.notifications())

    def test_auto_fallback_after_real_capture_failure(self):
        self.env["FAIL_PROBE"] = "h264_vaapi"
        self.env["FAIL_CAPTURE"] = "h264_nvenc"
        self.command("start", "--mode", "auto")
        state = self.wait_for(lambda s: s.get("state") == "recording")
        self.assertEqual(state["codec"], "libx264")
        self.command("stop")
        self.wait_for(lambda s: s.get("state") == "idle")
        self.assertIn("Аппаратное кодирование недоступно", self.notifications())
        self.assertEqual(len(list((self.base / "Видео/Recordings").glob("*.mp4"))), 1)

    def test_repeat_start_does_not_launch_second_session(self):
        self.command("start", "--mode", "cpu")
        first = self.wait_for(lambda s: s.get("state") == "recording")
        self.command("start", "--mode", "gpu")
        second = json.loads(self.command("status").stdout)
        self.assertEqual(first["pid"], second["pid"])
        self.assertEqual(second["state"], "recording")

    def test_toggle_during_start_cancels_without_success_notification(self):
        self.command("start", "--mode", "cpu")
        self.command("toggle")
        state = self.wait_for(lambda s: s.get("state") == "idle")
        self.assertEqual(state["message"], "Запуск записи отменён")
        self.assertNotIn("Запись экрана началась", self.notifications())


if __name__ == "__main__":
    unittest.main()
