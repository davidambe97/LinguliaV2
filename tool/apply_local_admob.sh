#!/usr/bin/env bash
# Copy the local AdMob iOS app ID into a gitignored xcconfig.
# Reads monetization.local.json. Does not print key values.
set -euo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
src="$root/monetization.local.json"
dest="$root/ios/Flutter/AdMob.local.xcconfig"

if [[ ! -f "$src" ]]; then
  echo "monetization.local.json is missing. Copy monetization.example.json first."
  exit 1
fi

python3 - "$src" "$dest" <<'PY'
import json
import pathlib
import sys

src = pathlib.Path(sys.argv[1])
dest = pathlib.Path(sys.argv[2])
data = json.loads(src.read_text())
app_id = str(data.get("ADMOB_IOS_APP_ID") or "").strip()
if not app_id:
    if dest.exists():
        dest.unlink()
    print("ADMOB_IOS_APP_ID is empty; iOS keeps the Google sample app ID.")
    raise SystemExit(0)
dest.write_text(
    "// Generated from monetization.local.json. Do not commit.\n"
    f"ADMOB_IOS_APP_ID = {app_id}\n"
)
print("Wrote ios/Flutter/AdMob.local.xcconfig from monetization.local.json.")
PY
