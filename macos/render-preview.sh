#!/usr/bin/env bash
# Developer tool: render the three widget views to PNG for comparison with the Android layout.
set -euo pipefail
cd "$(dirname "$0")"
SDK="$(xcrun --show-sdk-path)"
mkdir -p build/local
swiftc -parse-as-library -O -target "$(uname -m)-apple-macos14.0" -sdk "$SDK" \
  tools/RenderPreview.swift Shared/*.swift \
  -o build/local/render_preview \
  -framework SwiftUI -framework AppKit -framework CoreLocation
./build/local/render_preview "${1:-/tmp/azan-preview}"
