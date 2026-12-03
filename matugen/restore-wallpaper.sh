#!/usr/bin/env bash
# Возвращает обои при старте сессии. Если сохранённых обоев нет (первый запуск или файл удалён),
# ставятся стандартные из репозитория и по ним считается палитра.

CACHE="$HOME/.cache/current-wallpaper"
HERE="$(dirname "$(readlink -f "$0")")"
DEFAULT="$HERE/../wallpapers/default.jpg"

sleep 1
saved="$(cat "$CACHE" 2>/dev/null)"
if [[ -n "$saved" && -f "$saved" ]]; then
    awww img "$saved"
elif [[ -f "$DEFAULT" ]]; then
    bash "$HERE/wallpaper-sync.sh" "$(readlink -f "$DEFAULT")"
fi
