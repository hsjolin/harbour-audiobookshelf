#!/bin/sh
# Bygger RPM-paketet för ett Sailfish-mål och lägger resultatet i repo-roten.
# Körs i Sailfish SDK (lokalt via sfdk, eller i Docker i CI).
#   usage: ./scripts/build-rpm.sh SailfishOS-latest-aarch64
set -e

TARGET="${1:-SailfishOS-latest-aarch64}"
cd "$(dirname "$0")/.."

# I CI körs containern som root med HOME pekandes mot en katalog utan skrivrätt
# för mb2 — säkerställ ett skrivbart HOME först.
if [ ! -w "${HOME:-/nonexistent}" ]; then
    export HOME=/tmp
fi

# Generera .qm från .ts så att paketet alltid får aktuella översättningar.
# Filnamnet arvs INTE från appnamnet (audiobookshelf-*.qm, inte harbour-*):
# libsailfishapp installerar en egen intern translator som letar efter
# <appnamn>-<språk>.qm och den får inte hitta filerna (se main.cpp).
# Den incheckade .qm-filen är reserv för miljöer utan lrelease; lrelease
# ligger i qt5:s bin-katalog i Sailfish SDK och vanligtvis även i PATH.
LRELEASE="$(command -v lrelease || true)"
[ -n "$LRELEASE" ] || LRELEASE="/usr/lib64/qt5/bin/lrelease"
if [ -x "$LRELEASE" ]; then
    "$LRELEASE" translations/audiobookshelf-sv.ts
else
    echo "VARNING: lrelease hittades inte — använder .qm-filen från repot"
fi

# RPMS/ skapas i nuvarande katalog (repo-roten) automatiskt av mb2
mb2 -t "$TARGET" -s rpm/harbour-audiobookshelf.spec build

mkdir -p dist
find . -path ./dist -prune -o -name 'harbour-audiobookshelf-*.rpm' -not -name '*-debug*' -exec cp {} dist/ \;
echo "Byggde:"
ls -1 dist/
