#!/bin/sh
# Builds a sideload zip that shows one language on a Roku set to English,
# for checking a translation without changing the device's language.
#
# Roku's tr() reads locale/<device locale>/translations.ts and nothing can
# point it elsewhere at run time (there is no API to set the locale, and the
# built-in can't be replaced), so this copies the chosen language's file into
# the English locale folders of a throwaway package. Never upload this zip:
# it is a test build. Usage:
#   scripts/package-locale.sh de_DE
#   curl --digest -u "rokudev:$ROKU_DEV_PASSWORD" -F mysubmit=Replace \
#        -F archive=@out/sashimi-roku-de_DE.zip http://$ROKU_DEV_TARGET/plugin_install
set -eu
loc="${1:?usage: scripts/package-locale.sh <locale, e.g. de_DE>}"
cd "$(dirname "$0")/.."
if [ ! -f "locale/$loc/translations.ts" ]; then
    echo "no locale/$loc/translations.ts" >&2
    exit 1
fi
npx bsc >/dev/null
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cp -R out/. "$tmp/"
rm -f "$tmp"/*.zip
# Every English id a Roku reports, so the device's English variant reads it.
for en in en_US en_GB en_CA en_AU; do
    mkdir -p "$tmp/locale/$en"
    cp "locale/$loc/translations.ts" "$tmp/locale/$en/translations.ts"
done
zipPath="$(pwd)/out/sashimi-roku-$loc.zip"
rm -f "$zipPath"
(cd "$tmp" && zip -qr -9 "$zipPath" . -x '.*')
echo "out/sashimi-roku-$loc.zip"
