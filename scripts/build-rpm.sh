#!/bin/sh
# Bygger RPM-paketet för ett Sailfish-mål och lägger resultatet i repo-roten.
# Körs i Sailfish SDK (lokalt via sfdk, eller i Docker i CI).
#   usage: ./scripts/build-rpm.sh SailfishOS-latest-aarch64
set -e

TARGET="${1:-SailfishOS-latest-aarch64}"
cd "$(dirname "$0")/.."

# RPMS/ skapas i nuvarande katalog (repo-roten) automatiskt av mb2
mb2 -t "$TARGET" -s rpm/harbour-audiobookshelf.spec build

mkdir -p dist
cp RPMS/*/harbour-audiobookshelf-*.rpm dist/
echo "Byggde:"
ls -1 dist/
