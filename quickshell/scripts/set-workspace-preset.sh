#!/bin/bash
# Сохраняет пресет анимации рабочих столов и перечитывает конфиг Hyprland.
# $1 — id пресета из hypr/conf/workspace_presets.lua

set -eu

preset=${1:-}
case "$preset" in
    ""|*[!a-z]*) echo "Неверное имя пресета: $preset" >&2; exit 1 ;;
esac

echo "$preset" > "${XDG_CONFIG_HOME:-$HOME/.config}/hypr/workspace-preset"
hyprctl reload >/dev/null
