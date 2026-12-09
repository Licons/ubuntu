#!/usr/bin/env bash
set -euo pipefail

# nemo-terminal 6.8.0 không hiện ô terminal trên nemo 6.8.x: NemoWindowSlot có thêm Revealer (3 con)
# mà extension chỉ chèn khi slot có đúng 2 con. Thay bằng bản upstream master đã sửa.
# Ubuntu không đóng gói nemo-terminal ⇒ cài luôn bản upstream + schema (cần nemo-python, gir1.2-vte-2.91).
# Chạy lại được: gói đã có bản sửa (hoặc đã vá) thì bỏ qua. pacman -Syu ghi đè lại bản lỗi ⇒ chạy lại script.

FILE=/usr/share/nemo-python/extensions/nemo_terminal.py
SCHEMA=/usr/share/glib-2.0/schemas/org.nemo.extensions.nemo-terminal.gschema.xml
SRC=https://raw.githubusercontent.com/linuxmint/nemo-extensions/master/nemo-terminal/src
BROKEN='len(crowbar_pp_children) == 2'

[[ -d $(dirname "$FILE") ]] || { echo "==> nemo-python not installed, skip"; exit 0; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

if [[ ! -f $SCHEMA ]]; then
    curl -sfL "$SRC/$(basename "$SCHEMA")" -o "$TMP/schema.xml"
    sudo install -m644 "$TMP/schema.xml" "$SCHEMA"
    sudo glib-compile-schemas "$(dirname "$SCHEMA")"
fi

if [[ -f $FILE ]] && ! grep -qF "$BROKEN" "$FILE"; then
    echo "==> nemo-terminal already fixed, skip"
    exit 0
fi

curl -sfL "$SRC/nemo_terminal.py" -o "$TMP/nemo_terminal.py"
if grep -qF "$BROKEN" "$TMP/nemo_terminal.py"; then
    echo "==> upstream master still has the old check, not patching" >&2
    exit 1
fi
/usr/bin/python3 -m py_compile "$TMP/nemo_terminal.py"

sudo install -m644 "$TMP/nemo_terminal.py" "$FILE"
echo "==> nemo-terminal patched. Restart Nemo: nemo -q"
