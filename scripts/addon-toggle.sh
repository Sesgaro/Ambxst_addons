#!/usr/bin/env bash
# addon-toggle.sh <addon_id> <true|false>

set -euo pipefail

ADDON_ID="$1"
ENABLED="$2" # "true" o "false"
ADDONS_DIR="$HOME/.config/ambxst/addons"
CONFIG_FILE="$ADDONS_DIR/addons.json"

if [ -z "$ADDON_ID" ] || [ -z "$ENABLED" ]; then
  echo '{"error":"Se requiere addon_id y enabled (true|false)"}' >&2
  exit 1
fi

python3 - <<PYEOF
import json

config_file = "$CONFIG_FILE"
addon_id = "$ADDON_ID"
enabled = "$ENABLED" == "true"

try:
    with open(config_file, 'r') as f:
        addons = json.load(f)
except:
    addons = []

for a in addons:
    if a.get('id') == addon_id:
        a['enabled'] = enabled
        break

with open(config_file, 'w') as f:
    json.dump(addons, f, indent=2, ensure_ascii=False)

# Imprimir lista actualizada
print(json.dumps(addons, ensure_ascii=False))
PYEOF
