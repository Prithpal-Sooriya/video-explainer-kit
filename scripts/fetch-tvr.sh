#!/usr/bin/env bash
# Fetch the tiny-video-renderer tarball pinned in tvr.pin into render/ (vw.ts, layout-check.js,
# LICENSE). Idempotent: skips when the pinned copy is already in place. Build-time dependency
# for CI, scripts/release.sh, and setup.sh; the published bundle carries the result.
set -euo pipefail

KIT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=../tvr.pin
. "$KIT/tvr.pin"
DEST="$KIT/render"
MARKER="$DEST/.fetched"

[ -n "${TVR_URL:-}" ] || { echo "fetch-tvr.sh: tvr.pin is missing TVR_URL"; exit 1; }
[ -n "${TVR_SHA256:-}" ] || { echo "fetch-tvr.sh: tvr.pin is missing TVR_SHA256; pin the tiny-video-renderer release first"; exit 1; }

if [ -f "$MARKER" ] && [ "$(cat "$MARKER")" = "$TVR_SHA256" ] && [ -f "$DEST/vw.ts" ] && [ -f "$DEST/layout-check.js" ] && [ -f "$DEST/LICENSE" ]; then
	echo "fetch-tvr.sh: pinned tiny-video-renderer already present in render/"
	exit 0
fi

sha256() {
	if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d" " -f1
	else shasum -a 256 "$1" | cut -d" " -f1
	fi
}

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
curl -fsSL "$TVR_URL" -o "$TMP/tvr.tar.gz"
ACTUAL="$(sha256 "$TMP/tvr.tar.gz")"
[ "$ACTUAL" = "$TVR_SHA256" ] || { echo "fetch-tvr.sh: sha256 mismatch for $TVR_URL" >&2; echo "  pin:  $TVR_SHA256" >&2; echo "  got:  $ACTUAL" >&2; exit 1; }

tar -xzf "$TMP/tvr.tar.gz" -C "$TMP"
SRC="$(echo "$TMP"/tiny-video-renderer-*/)"
for f in vw.ts layout-check.js LICENSE; do
	[ -f "$SRC/$f" ] || { echo "fetch-tvr.sh: $TVR_URL does not contain $f"; exit 1; }
done

rm -rf "$DEST"
mkdir -p "$DEST"
cp "$SRC/vw.ts" "$SRC/layout-check.js" "$SRC/LICENSE" "$DEST/"
printf '%s\n' "$TVR_SHA256" >"$MARKER"
echo "fetch-tvr.sh: tiny-video-renderer verified and extracted into render/ ($TVR_URL)"
