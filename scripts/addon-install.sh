#!/usr/bin/env bash
# addon-install.sh <zip_path>
# Installs an addon from a .zip and updates addons.json
# Prints the installed addon JSON entry to stdout

set -euo pipefail

ZIP_PATH="$1"
ADDONS_DIR="$HOME/.config/ambxst/addons"
CONFIG_FILE="$ADDONS_DIR/addons.json"
TMP_DIR="$ADDONS_DIR/__tmp_install"

if [ -z "$ZIP_PATH" ] || [ ! -f "$ZIP_PATH" ]; then
  echo '{"error":"zip file not found"}' >&2
  exit 1
fi

mkdir -p "$ADDONS_DIR"
rm -rf "$TMP_DIR"
mkdir -p "$TMP_DIR"

if ! unzip -o "$ZIP_PATH" -d "$TMP_DIR" >/dev/null 2>&1; then
  echo '{"error":"could not unzip file"}' >&2
  rm -rf "$TMP_DIR"
  exit 1
fi

if [ ! -f "$TMP_DIR/manifest.json" ]; then
  INNER=$(find "$TMP_DIR" -maxdepth 1 -mindepth 1 -type d | head -1)
  if [ -z "$INNER" ] || [ ! -f "$INNER/manifest.json" ]; then
    echo '{"error":"manifest.json not found in zip"}' >&2
    rm -rf "$TMP_DIR"
    exit 1
  fi
else
  INNER="$TMP_DIR"
fi

MANIFEST="$INNER/manifest.json"

ADDON_ID=$(grep -o '"id"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_NAME=$(grep -o '"name"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"name"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_DESC=$(grep -o '"description"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"description"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_VERSION=$(grep -o '"version"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"version"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_AUTHOR=$(grep -o '"author"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"author"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_ICON=$(grep -o '"icon"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"icon"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_ENTRY=$(grep -o '"entry"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"entry"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')
ADDON_CATEGORY=$(grep -o '"category"[[:space:]]*:[[:space:]]*"[^"]*"' "$MANIFEST" | head -1 |
  sed 's/.*"category"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/')

[ -z "$ADDON_ID" ] && ADDON_ID=$(basename "$INNER")
[ -z "$ADDON_NAME" ] && ADDON_NAME="$ADDON_ID"
[ -z "$ADDON_VERSION" ] && ADDON_VERSION="1.0.0"
[ -z "$ADDON_AUTHOR" ] && ADDON_AUTHOR="Unknown"
[ -z "$ADDON_ICON" ] && ADDON_ICON="logo.png"
[ -z "$ADDON_ENTRY" ] && ADDON_ENTRY="shell.qml"
[ -z "$ADDON_CATEGORY" ] && ADDON_CATEGORY="other"

DEST="$ADDONS_DIR/$ADDON_ID"
ICON_PATH="$DEST/$ADDON_ICON"

rm -rf "$DEST"
mv "$INNER" "$DEST"
rm -rf "$TMP_DIR"

NEW_ENTRY=$(printf '{"id":"%s","name":"%s","description":"%s","version":"%s","author":"%s","icon":"%s","entry":"%s","category":"%s","enabled":true,"path":"%s"}' \
  "$ADDON_ID" \
  "$ADDON_NAME" \
  "$ADDON_DESC" \
  "$ADDON_VERSION" \
  "$ADDON_AUTHOR" \
  "$ICON_PATH" \
  "$ADDON_ENTRY" \
  "$ADDON_CATEGORY" \
  "$DEST/")

python3 - <<PYEOF
import json

config_file = "$CONFIG_FILE"
new_entry_raw = r"""$NEW_ENTRY"""

try:
    with open(config_file, 'r') as f:
        addons = json.load(f)
except:
    addons = []

new_entry = json.loads(new_entry_raw)

idx = next((i for i, a in enumerate(addons) if a.get('id') == new_entry['id']), -1)
if idx >= 0:
    addons[idx] = new_entry
else:
    addons.append(new_entry)

with open(config_file, 'w') as f:
    json.dump(addons, f, indent=2, ensure_ascii=False)

print(json.dumps(new_entry, ensure_ascii=False))
PYEOF
