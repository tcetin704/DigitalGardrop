#!/usr/bin/env bash
# Gerçek veritabanı ve yüklenen fotoğraflar kullanılmaz.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
WEB="$ROOT/DigitalGardrop_web/DigitalGardrop.Web"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/dg-test6.XXXXXX")"
PID=""
cleanup() {
    if [[ -n "$PID" ]]; then kill "$PID" 2>/dev/null || true; wait "$PID" 2>/dev/null || true; fi
    rm -rf "$TMP"
}
trap cleanup EXIT
PORT="${DG_TEST_PORT:-5067}"
if curl --max-time 1 -s -o /dev/null "http://127.0.0.1:$PORT/"; then echo "Port $PORT kullanımda. DG_TEST_PORT=5068 ile tekrar deneyin."; exit 1; fi
command -v rsync >/dev/null
# Ayrı kaynak kopyası, uygulama varsayılan DB yoluna dönse bile asıl DB'yi kullanamaz.
mkdir -p "$TMP/web" "$TMP/test"
rsync -a --exclude='bin/' --exclude='obj/' --exclude='*.db*' --exclude='*.sqlite*' --exclude='wwwroot/uploads/' --exclude='.git/' "$WEB/" "$TMP/web/"
cp "$HERE/Program.cs" "$HERE/Hafta6.HttpTests.csproj" "$TMP/test/"
cd "$TMP/web"
dotnet build
ASPNETCORE_ENVIRONMENT=Development Database__Provider=Sqlite Database__SqlitePath="$TMP/test.db" dotnet bin/Debug/net10.0/DigitalGardrop.Web.dll --environment Development --Database:Provider Sqlite --Database:SqlitePath "$TMP/test.db" --urls "http://127.0.0.1:$PORT" > "$TMP/server.log" 2>&1 &
PID=$!
READY=0
for i in $(seq 1 45); do
    if ! kill -0 "$PID" 2>/dev/null; then cat "$TMP/server.log"; exit 1; fi
    if curl --max-time 1 -sf "http://127.0.0.1:$PORT/Account/Login" >/dev/null; then READY=1; break; fi
    sleep 1
done
if [[ "$READY" != 1 ]]; then cat "$TMP/server.log"; exit 1; fi
if ! dotnet run --project "$TMP/test/Hafta6.HttpTests.csproj" -- "http://127.0.0.1:$PORT" "$TMP"; then
    echo 'HTTP testinde hata; geçici sunucu logunun son 60 satırı:'; tail -n 60 "$TMP/server.log"; exit 1
fi
