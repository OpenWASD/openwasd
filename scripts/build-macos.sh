#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
echo "=== Building OpenWASD for macOS ==="

(cd "$ROOT_DIR/engine" && cargo build --release)
(cd "$ROOT_DIR/app" && flutter pub get && flutter build macos --release)

APP_BUNDLE="$ROOT_DIR/app/build/macos/Build/Products/Release/openwasd_app.app"
cp "$ROOT_DIR/engine/target/release/openwasd-engine" "$APP_BUNDLE/Contents/MacOS/openwasd-engine"
chmod +x "$APP_BUNDLE/Contents/MacOS/openwasd-engine"

echo ""
echo "Build complete! macOS app ready at: $APP_BUNDLE"
echo "Grant Accessibility & Input Monitoring permissions in System Settings -> Privacy & Security."
