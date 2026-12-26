#!/bin/sh
# Saves screenshots of every screen, using real papers.
#   tool/screenshots/run.sh PACK_DIR OUT_DIR [small-|big-]
# PACK_DIR holds content-pack JSON files, such as biology-2017.json.
# With no size, the 390x844 run is made.
set -e
cd "$(dirname "$0")/../.."
mkdir -p "$2"
PACKS="$1" OUT="$2" FLUTTER_ROOT="$(dirname "$(dirname "$(readlink -f "$(command -v flutter)")")")" \
  flutter test --no-pub tool/screenshots/screens_test.dart --name "screens ${3:-}\$"
