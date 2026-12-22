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
root="$(cd .. && pwd)"
demo="$root/tanitim"
api="${DG_API_URL:-http://127.0.0.1:51897}"
if [[ -z "${DG_API_URL:-}" ]] && ! curl -fsS --max-time 3 "$api/Account/Login" >/dev/null 2>&1; then
  command -v dotnet >/dev/null || { echo ".NET 10 SDK gerekli."; exit 1; }
  [[ -f "$demo/tanitim.db" && -d "$demo/site/uploads" ]] || { echo "Tanıtım verileri eksik. DG_API_URL ile çalışan API adresini belirtin."; exit 1; }
  cd "$root/DigitalGardrop_web/DigitalGardrop.Web"
  dotnet build
  ASPNETCORE_ENVIRONMENT=Development DOTNET_ENVIRONMENT=Development \
  Database__Provider=Sqlite Database__SqlitePath="$demo/tanitim.db" ASPNETCORE_WEBROOT="$demo/site" \
  dotnet bin/Debug/net10.0/DigitalGardrop.Web.dll --urls "$api" --SeedAdmin:Email= --StyleAssistant:Endpoint= --StyleAssistant:Provider= >"$demo/mac-web.log" 2>&1 &
  server=$!
  trap 'kill "$server" 2>/dev/null || true' EXIT
  for i in {1..45}; do
    curl -fsS --max-time 2 "$api/Account/Login" >/dev/null 2>&1 && break
    sleep 1
  done
  cd "$root/mobile"
fi
curl -fsS --max-time 5 "$api/Account/Login" >/dev/null || { echo "Sunucuya erişilemedi."; exit 1; }
flutter pub get
xcrun simctl bootstatus "$device" -b
open -a Simulator --args -CurrentDeviceUDID "$device"
flutter run -d "$device" --dart-define="API_BASE_URL=$api"
