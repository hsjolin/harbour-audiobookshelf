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

# RPMS/ skapas i nuvarande katalog (repo-roten) automatiskt av mb2
mb2 -t "$TARGET" -s rpm/harbour-audiobookshelf.spec build

mkdir -p dist
find . -path ./dist -prune -o -name 'harbour-audiobookshelf-*.rpm' -not -name '*-debug*' -exec cp {} dist/ \;
echo "Byggde:"
ls -1 dist/
