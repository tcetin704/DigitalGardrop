#!/usr/bin/env bash
# İzole geçici SQLite ve test hesapları; mevcut kullanıcı verileri/anahtarları kullanılmaz.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
WEB="$ROOT/DigitalGardrop_web/DigitalGardrop.Web"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/dg-test-ui.XXXXXX")"
TMP="$(cd "$TMP" && pwd -P)"
PID=""
cleanup() {
    if [[ -n "$PID" ]]; then kill "$PID" 2>/dev/null || true; wait "$PID" 2>/dev/null || true; fi
    rm -rf "$TMP"
}
trap cleanup EXIT
PORT="${DG_TEST_PORT:-5079}"
if curl --max-time 1 -s -o /dev/null "http://127.0.0.1:$PORT/"; then echo "Port $PORT kullanımda."; exit 1; fi
TEST="$TMP/tools/arayuz-test"
TMPWEB="$TMP/DigitalGardrop_web/DigitalGardrop.Web"
mkdir -p "$TMPWEB" "$TEST"
tar -C "$WEB" --exclude='./bin' --exclude='./obj' --exclude='*.db*' --exclude='*.sqlite*' --exclude='./wwwroot/uploads' --exclude='./appsettings.Development.json' -cf - . | tar -C "$TMPWEB" -xf -
cp "$HERE/Program.cs" "$HERE/Arayuz.HttpTests.csproj" "$TEST/"
cd "$TMPWEB"
dotnet build "$TEST/Arayuz.HttpTests.csproj"
ASPNETCORE_ENVIRONMENT=Development TryOn__Enabled=false TryOn__ApiKey=' ' StyleAi__ApiKey=' ' OPENAI_API_KEY=' ' SeedAdmin__Email=' ' SeedAdmin__Password=' ' \
    dotnet bin/Debug/net10.0/DigitalGardrop.Web.dll --environment Development --Database:Provider Sqlite --Database:SqlitePath "$TMP/test.db" --urls "http://127.0.0.1:$PORT" > "$TMP/server.log" 2>&1 &
PID=$!
READY=0
for i in $(seq 1 45); do
    if ! kill -0 "$PID" 2>/dev/null; then cat "$TMP/server.log"; exit 1; fi
    if curl --max-time 1 -sf "http://127.0.0.1:$PORT/Account/Login" >/dev/null; then READY=1; break; fi
    sleep 1
done
if [[ "$READY" != 1 ]]; then cat "$TMP/server.log"; exit 1; fi
if ! dotnet run --no-build --project "$TEST/Arayuz.HttpTests.csproj" -- "http://127.0.0.1:$PORT"; then
    echo 'Test hata verdi; geçici sunucu logu:'; tail -n 60 "$TMP/server.log"; exit 1
fi
