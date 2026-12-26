#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
echo "=== Building OpenWASD for Linux ==="

(cd "$ROOT_DIR/engine" && cargo build --release)
(cd "$ROOT_DIR/app" && flutter pub get && flutter build linux --release)

BUNDLE_DIR="$ROOT_DIR/app/build/linux/x64/release/bundle"
cp "$ROOT_DIR/engine/target/release/openwasd-engine" "$BUNDLE_DIR/openwasd-engine"
chmod +x "$BUNDLE_DIR/openwasd-engine"

echo ""
echo "Build complete! Bundle ready at: $BUNDLE_DIR"
echo "To enable virtual Xbox 360/DS4 & Stadia HID permissions without root:"
echo "  sudo cp $ROOT_DIR/scripts/99-openwasd.rules /etc/udev/rules.d/"
echo "  sudo udevadm control --reload-rules && sudo udevadm trigger"
echo "  sudo usermod -aG input \$USER"
