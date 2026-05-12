#!/usr/bin/env bash
# addon-remove.sh <addon_id>

set -euo pipefail

ADDON_ID="$1"
ADDONS_DIR="$HOME/.config/ambxst/addons"
CONFIG_FILE="$ADDONS_DIR/addons.json"

if [ -z "$ADDON_ID" ]; then
  echo '{"error":"Se requiere addon_id"}' >&2
  exit 1
fi

rm -rf "$ADDONS_DIR/$ADDON_ID"

python3 - <<PYEOF
import json

config_file = "$CONFIG_FILE"
addon_id = "$ADDON_ID"

try:
    with open(config_file, 'r') as f:
        addons = json.load(f)
except:
    addons = []

addons = [a for a in addons if a.get('id') != addon_id]

with open(config_file, 'w') as f:
    json.dump(addons, f, indent=2, ensure_ascii=False)

# Imprimir lista actualizada para que QML la lea
print(json.dumps(addons, ensure_ascii=False))
PYEOF
