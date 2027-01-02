#!/usr/bin/env bash
set -euo pipefail

# Lightweight smoke check that compiles in this environment (no Xcode SDK needed).
# For the full XCTest suite, run `swift test` with Xcode's command-line tools active.

echo "== LuxFiles smoke check =="

# 1. Product compiles.
if ! swift build; then
  echo "FAIL: swift build" >&2
  exit 1
fi

# 2. Release product compiles.
if ! swift build -c release; then
  echo "FAIL: swift build -c release" >&2
  exit 1
fi

# 3. App bundle builds.
if ! bash scripts/build_app.sh; then
  echo "FAIL: scripts/build_app.sh" >&2
  exit 1
fi

# 4. Built binary exists and is executable.
BIN="$(pwd)/dist/LuxFiles.app/Contents/MacOS/LuxFiles"
if [ ! -x "$BIN" ]; then
  echo "FAIL: missing executable $BIN" >&2
  exit 1
fi

echo "== smoke check passed =="
