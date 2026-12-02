#!/usr/bin/env bash
# Build the release bundle (the whole kit + the fetched tiny-video-renderer in render/ + fonts)
# and its sha256 sidecar for the current commit. Does not tag or publish — pushing a v* tag
# makes .github/workflows/release.yml run this and attach the bundle to the GitHub release.
# Requires scripts/fetch-tvr.sh to have run.
set -euo pipefail

VERSION="${1:-}"
[ -n "$VERSION" ] || { echo "usage: scripts/release.sh <version>  (e.g. 0.2.0)"; exit 1; }
NAME="video-explainer-kit"
PREFIX="${NAME}-${VERSION}"
KIT="$(cd "$(dirname "$0")/.." && pwd)"
GIT_SHA="$(git rev-parse --short HEAD)"
OUT="$KIT/dist/${PREFIX}.tar.gz"

# shellcheck source=../tvr.pin
. "$KIT/tvr.pin"
[ -n "${TVR_URL:-}" ] || { echo "release.sh: tvr.pin is missing TVR_URL"; exit 1; }
[ -n "${TVR_SHA256:-}" ] || { echo "release.sh: tvr.pin is missing TVR_SHA256; pin the tiny-video-renderer release first"; exit 1; }

git diff --quiet || { echo "release.sh: uncommitted changes; commit first"; exit 1; }
git diff --cached --quiet || { echo "release.sh: staged changes; commit first"; exit 1; }

sha256() {
	if command -v sha256sum >/dev/null 2>&1; then sha256sum "$1" | cut -d" " -f1
	else shasum -a 256 "$1" | cut -d" " -f1
	fi
}

# render/ is gitignored and the .fetched marker only records the tarball, so compare the
# local bytes against a fresh copy of the pin before trusting them into the bundle.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
VERIFY="$STAGE/tvr-verify"
mkdir -p "$VERIFY"
curl -fsSL "$TVR_URL" -o "$VERIFY/tvr.tar.gz"
ACTUAL="$(sha256 "$VERIFY/tvr.tar.gz")"
[ "$ACTUAL" = "$TVR_SHA256" ] || { echo "release.sh: sha256 mismatch for $TVR_URL" >&2; echo "  pin:  $TVR_SHA256" >&2; echo "  got:  $ACTUAL" >&2; exit 1; }
tar --strip-components=1 -xzf "$VERIFY/tvr.tar.gz" -C "$VERIFY"
for f in vw.ts layout-check.js LICENSE; do
	[ -f "$VERIFY/$f" ] || { echo "release.sh: $TVR_URL does not contain $f"; exit 1; }
	cmp -s "$VERIFY/$f" "$KIT/render/$f" || { echo "release.sh: render/$f differs from the pin in tvr.pin; restore it: rm -f render/.fetched && scripts/fetch-tvr.sh"; exit 1; }
done

ROOT="$STAGE/$PREFIX"
mkdir -p "$ROOT/render"
git archive --format=tar HEAD | tar -x -C "$ROOT"
cp "$KIT/render/vw.ts" "$KIT/render/layout-check.js" "$KIT/render/LICENSE" "$ROOT/render/"
printf '%s\n' "$TVR_SHA256" >"$ROOT/render/.fetched"

mkdir -p "$KIT/dist"
tar -czf "$OUT" -C "$STAGE" "$PREFIX"
printf '%s  %s\n' "$(sha256 "$OUT")" "$(basename "$OUT")" >"${OUT}.sha256"

echo "built $OUT ($(du -h "$OUT" | cut -f1)) from ${GIT_SHA} (renderer pinned in tvr.pin)"
echo "verify: sha256sum -c ${PREFIX}.tar.gz.sha256"
echo "publish (maintainer): git tag v${VERSION} && git push origin v${VERSION}"
echo "  the release workflow then rebuilds this bundle and attaches it to the GitHub release"
