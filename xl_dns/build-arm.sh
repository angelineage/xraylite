#!/bin/sh
# Build xl_dns for ARMv7 soft-float Linux (musl static), e.g. R6300v2 / K3.
# Usage:
#   ./build-arm.sh            # release binary
#   ./build-arm.sh --upx      # also UPX 3.94 --lzma -9 the binary (kernel 2.6.36 safe)
# Requirements: cargo + target armv7-unknown-linux-musleabi, plus Zig wrappers from
# /d/Documents/Buddy/toolchains (override with TOOLCHAINS_DIR=/path).
set -e
cd "$(dirname "$0")"

TOOLS=${TOOLCHAINS_DIR:-/d/Documents/Buddy/toolchains}
if [ -d "$TOOLS" ]; then
	export PATH="$HOME/.cargo/bin:$TOOLS/zig/zig-x86_64-windows-0.17.1:$TOOLS/upx/upx394w:$PATH"
	if [ -f "$TOOLS/env.sh" ]; then
		. "$TOOLS/env.sh"
	fi
else
	export PATH="$HOME/.cargo/bin:$PATH"
fi

cargo build --release --target armv7-unknown-linux-musleabi
BIN=target/armv7-unknown-linux-musleabi/release/xl_dns
ls -l "$BIN"

if [ "$1" = "--upx" ]; then
	UPX=$(command -v upx 2>/dev/null || echo "$TOOLS/upx/upx394w/upx.exe")
	UPXBIN=${BIN}.upx
	cp -f "$BIN" "$UPXBIN"
	"$UPX" --lzma -9 -q "$UPXBIN"
	ls -l "$UPXBIN"
fi
