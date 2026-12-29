#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
if [[ "$(uname -s)" != Darwin ]]; then
  echo "Bu komut macOS ve Xcode gerektirir." >&2
  exit 2
fi
for tool in flutter xcrun python3; do
  command -v "$tool" >/dev/null || { echo "$tool bulunamadı. PATH ayarını kontrol edin." >&2; exit 1; }
done
device="$(xcrun simctl list devices available -j | python3 -c '
import sys, json
devices=[x for key,vals in json.load(sys.stdin)["devices"].items() if ".iOS-" in key for x in vals if x["name"].startswith("iPhone")]
if not devices: sys.exit("Xcode üzerinden iPhone simülatörü kurun.")
print(next((x for x in devices if x["state"]=="Booted"), devices[0])["udid"])
')"
api="${DG_API_URL:-http://localhost:5038}"
if ! curl -fsS --max-time 5 "$api/Account/Login" >/dev/null; then
  echo "API erişilemiyor. Web sunucusunu başlat veya DG_API_URL ayarla." >&2
  exit 1
fi
flutter pub get
xcrun simctl bootstatus "$device" -b
open -a Simulator --args -CurrentDeviceUDID "$device"
flutter run -d "$device" --dart-define="API_BASE_URL=$api"
