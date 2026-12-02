#!/usr/bin/env python3
"""Сопрягает Bluetooth-устройство по адресу: bt-pair.py <MAC>.

Quickshell сам не умеет отвечать на запросы сопряжения (у него нет агента BlueZ), поэтому на время
сопряжения запускается bluetoothctl с агентом DisplayYesNo под псевдотерминалом, а его запросы
передаются панели строками на stdout. Панель отвечает строками на stdin.

Строки на stdout (одна строка — одно событие):
    PASSKEY 123456   показать код: он должен совпасть с кодом на устройстве; ответ — «yes» или «no» на stdin
    ERR <текст>      причина неудачи
Остальное (авторизация сервисов, trust, connect) делается само.
Код выхода: 0 — сопряжено, 1 — не удалось, 2 — не найден bluetoothctl.
"""
import os
import pty
import re
import select
import shutil
import subprocess
import sys
import time

TIMEOUT = 90  # секунд на всё сопряжение, включая время на подтверждение кода

ANSI = re.compile(r"\x1b\[[0-9;?]*[A-Za-z]|\x1b\][^\x07]*\x07|\r")


def out(line):
    print(line, flush=True)


def powered_controller():
    """Адрес включённого контроллера: адаптеров может быть несколько (встроенный и свисток)."""
    try:
        listing = subprocess.run(["bluetoothctl", "list"], capture_output=True, text=True, timeout=5).stdout
        for line in listing.splitlines():
            parts = line.split()
            if len(parts) >= 2 and parts[0] == "Controller":
                shown = subprocess.run(["bluetoothctl", "show", parts[1]], capture_output=True,
                                       text=True, timeout=5).stdout
                if "Powered: yes" in shown:
                    return parts[1]
    except (OSError, subprocess.SubprocessError):
        pass
    return ""


def is_paired(mac):
    try:
        info = subprocess.run(["bluetoothctl", "info", mac], capture_output=True, text=True, timeout=5).stdout
        return "Paired: yes" in info
    except (OSError, subprocess.SubprocessError):
        return False


def main():
    if len(sys.argv) < 2 or not sys.argv[1]:
        return 1
    mac = sys.argv[1]
    if shutil.which("bluetoothctl") is None:
        return 2

    master, slave = pty.openpty()
    proc = subprocess.Popen(["bluetoothctl"], stdin=slave, stdout=slave, stderr=slave, close_fds=True)
    os.close(slave)

    def send(text):
        os.write(master, (text + "\n").encode())

    ctrl = powered_controller()
    if ctrl:
        send("select " + ctrl)
    send("agent DisplayYesNo")
    send("default-agent")
    send("pairable on")
    send("pair " + mac)

    buf = ""
    stage = "pair"        # pair -> connect
    waiting_passkey = False
    error = ""
    deadline = time.time() + TIMEOUT
    stdin_open = True

    while time.time() < deadline and proc.poll() is None:
        fds = [master] + ([sys.stdin] if stdin_open else [])
        ready, _, _ = select.select(fds, [], [], 0.5)

        if sys.stdin in ready:
            answer = sys.stdin.readline()
            if answer == "":
                stdin_open = False
            elif waiting_passkey:
                waiting_passkey = False
                send("yes" if answer.strip().lower() == "yes" else "no")

        if master in ready:
            try:
                chunk = os.read(master, 4096)
            except OSError:
                break
            if not chunk:
                break
            buf += ANSI.sub("", chunk.decode(errors="replace"))
            lines = buf.split("\n")
            buf = lines.pop()  # недописанный хвост остаётся в буфере
            # Запрос без перевода строки («Confirm passkey 123456 (yes/no): ») разбираем сразу
            if re.search(r"\(yes/no\):\s*$", buf):
                lines.append(buf)
                buf = ""
            for line in lines:
                m = re.search(r"Confirm passkey (\d{6})", line)
                if m:
                    waiting_passkey = True
                    out("PASSKEY " + m.group(1))
                elif re.search(r"Authorize service", line):
                    send("yes")            # устройство, которое мы сами сопрягаем, сервисы получает без вопросов
                elif re.search(r"Request (PIN code|passkey)|Enter (PIN|passkey)", line):
                    error = "устройству нужен PIN-код: такие устройства пока не поддерживаются"
                    send("quit")
                elif "Failed to pair" in line or "AuthenticationFailed" in line or "AuthenticationCanceled" in line:
                    error = error or line.strip()
                    send("quit")
                elif "Pairing successful" in line and stage == "pair":
                    stage = "connect"
                    send("trust " + mac)
                    send("connect " + mac)
                    deadline = min(deadline, time.time() + 20)  # на подключение достаточно 20 секунд
                elif stage == "connect" and ("Connection successful" in line or "Failed to connect" in line):
                    send("quit")

    send("quit")
    try:
        proc.wait(timeout=3)
    except subprocess.TimeoutExpired:
        proc.kill()

    ok = is_paired(mac)
    if not ok:
        out("ERR " + (error or "не удалось сопрячь: переведи устройство в режим сопряжения и попробуй снова"))
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
