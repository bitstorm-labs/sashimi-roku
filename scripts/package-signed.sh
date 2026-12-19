#!/bin/bash
# Build, sideload, sign, and download a store-ready .pkg from the dev device.
# Signing REQUIRES a physical Roku (no offline signer exists) — this script is
# the "release" step; cloud CI only builds the unsigned zip artifact.
# Password comes from macOS Keychain (service: sashimi-roku-signing).
set -euo pipefail
# No apostrophe in this message: macOS bash 3.2 reads one inside ${...:?...}
# as an opening quote and the whole script fails to parse.
DEVICE="${ROKU_DEV_TARGET:?set ROKU_DEV_TARGET to the address of the dev Roku}"
# The dev password lives in the Keychain too; a hard-coded default went stale.
DEVPW="${ROKU_DEV_PASSWORD:-$(security find-generic-password -s sashimi-roku-dev -a rokudev -w)}"
VERSION=$(grep -E "^(major|minor|build)_version" manifest | cut -d= -f2 | paste -sd. -)
SIGNPW=$(security find-generic-password -s sashimi-roku-signing -w)

# Passwords reach curl on stdin (-K -), never on its command line, where any
# local process could read them with ps; quoted for the config file by
# curl_cfg_quote, so any character in them arrives as itself.
. "$(dirname "$0")/curlcfg.sh"
rcurl() {
  local extra="$1"; shift
  { printf 'user = %s\ndigest\n' "$(curl_cfg_quote "rokudev:$DEVPW")"; printf '%s' "$extra"; } | curl -sf -K - "$@"
}

echo "==> build + sideload"
npm run --silent package >/dev/null
rcurl "" -F mysubmit=Replace -F archive=@sashimi.zip \
  "http://$DEVICE/plugin_install" | grep -q "Install Success" || { echo "sideload failed"; exit 1; }

echo "==> sign + package v$VERSION"
RESP=$(rcurl "$(printf 'form-string = %s\n' "$(curl_cfg_quote "passwd=$SIGNPW")")" \
  -F mysubmit=Package -F "app_name=Sashimi/$VERSION" -F "pkg_time=$(date +%s)000" \
  "http://$DEVICE/plugin_package")
PKGPATH=$(echo "$RESP" | grep -oE '"pkgPath":"[^"]+"' | head -1 | cut -d'"' -f4)
[ -z "$PKGPATH" ] && { echo "packaging failed:"; echo "$RESP" | grep -oE '"text":"[^"]*"' | head -3; exit 1; }
[[ "$PKGPATH" =~ ^pkgs/+[A-Za-z0-9_.-]+\.pkg$ ]] || { echo "unexpected package path"; exit 1; }

OUT="out/sashimi-signed-$VERSION.pkg"
rcurl "" -o "$OUT" "http://$DEVICE/$PKGPATH"
echo "==> $OUT ($(stat -f%z "$OUT") bytes) — upload at developer.roku.com"
