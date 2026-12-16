#!/usr/bin/env bash
# Собирает шейдеры в .qsb (нужен qsb из qt6-shadertools). Готовые .qsb лежат в репозитории,
# так что запускать это нужно только после правки .vert/.frag.
set -euo pipefail
cd "$(dirname "$0")"
qsb=${QSB:-$(command -v qsb || command -v qsb6 || true)}
[ -n "$qsb" ] || { echo "qsb не найден: поставьте qt6-shadertools" >&2; exit 1; }
"$qsb" --qt6 -o blob.vert.qsb blob.vert
"$qsb" --qt6 -o blob.frag.qsb blob.frag
echo "готово: blob.vert.qsb blob.frag.qsb"
