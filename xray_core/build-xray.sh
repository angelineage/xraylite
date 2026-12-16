#!/usr/bin/env bash
# Build Xray-core for R6300v2 (ARMv7l, kernel 2.6.36, GOARM=5 soft-float compatible, static).
# Usage: ./build-xray.sh [--install] [--tag v26.11.9]
set -euo pipefail

TAG="v26.11.9"
INSTALL=0
while [ $# -gt 0 ]; do
	case "$1" in
		--install) INSTALL=1 ;;
		--tag) shift; TAG="${1:-}" ;;
		*) echo "unknown argument: $1" >&2; exit 2 ;;
	esac
	shift
done

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/.." && pwd)"
TC="${TC:-/d/Documents/Buddy/toolchains}"
GO_BIN="${GO_BIN:-$TC/go/go/bin/go.exe}"
UPX_BIN="${UPX_BIN:-$TC/upx/upx394w/upx.exe}"
SRC="${XRAY_SRC:-$TC/xray-core/$TAG}"
OUT="$HERE/out"
RAW="$OUT/xray.raw"
PACKED="$OUT/xray"
COMMID="unknown"

[ -x "$GO_BIN" ] || { echo "Go not found: $GO_BIN" >&2; exit 1; }
[ -x "$UPX_BIN" ] || { echo "UPX not found: $UPX_BIN" >&2; exit 1; }

if [ ! -d "$SRC/.git" ]; then
	echo ">> cloning XTLS/Xray-core $TAG into $SRC"
	mkdir -p "$(dirname "$SRC")"
	git clone --depth 1 --branch "$TAG" https://github.com/XTLS/Xray-core.git "$SRC"
fi

mkdir -p "$OUT"
export PATH="$(dirname "$GO_BIN"):$PATH"
export GOPROXY="${GOPROXY:-https://goproxy.cn,direct}"
export GOSUMDB="${GOSUMDB:-sum.golang.google.cn}"

COMMID="$(git -C "$SRC" describe --always --dirty 2>/dev/null || echo unknown)"
echo ">> building Xray $TAG ($COMMID) for linux/arm GOARM=5"
(cd "$SRC" && go mod download && \
	CGO_ENABLED=0 GOOS=linux GOARCH=arm GOARM=5 "$GO_BIN" build \
		-o "$RAW" \
		-trimpath -buildvcs=false -gcflags="all=-l=4" \
		-ldflags="-X github.com/xtls/xray-core/core.build=${COMMID} -s -w -buildid=" \
		./main)

cp -f "$RAW" "$PACKED"
"$UPX_BIN" --lzma -9 -q "$PACKED"
ls -l "$RAW" "$PACKED"
md5sum "$PACKED"

if [ "$INSTALL" = "1" ]; then
	cp -f "$PACKED" "$REPO/xraylite/bin/xray"
	chmod 644 "$REPO/xraylite/bin/xray"
	VERSION="${TAG#v}"
	DST="$REPO/380_armv5/xray/v$VERSION"
	mkdir -p "$DST"
	cp -f "$PACKED" "$DST/xray"
	printf '%s  xray\n' "$(md5sum "$DST/xray" | awk '{print $1}')" > "$DST/md5sum.txt"
	printf 'v%s\n' "$VERSION" > "$REPO/380_armv5/xray/latest.txt"
	echo ">> installed to xraylite/bin/xray and 380_armv5/xray/v$VERSION"
fi
