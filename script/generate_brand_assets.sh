#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ICON_BUNDLE="$ROOT_DIR/Assets/AppIcon.icon"
MENU_MASTER="$ROOT_DIR/Assets/Brand/HydrogenMenuBarTemplate.svg"
ASSETS_CAR_OUTPUT="$ROOT_DIR/Resources/Assets.car"
ICON_OUTPUT="$ROOT_DIR/Resources/AppIcon.icns"
MENU_OUTPUT="$ROOT_DIR/Resources/HydrogenMenuBarTemplate.png"
PREVIEW_OUTPUT="$ROOT_DIR/Assets/Brand/HydrogenIcon-preview.png"
WORK_DIR="$(mktemp -d "${TMPDIR:-/tmp}/hydrogen-brand.XXXXXX")"

cleanup() {
  rm -rf "$WORK_DIR"
}
trap cleanup EXIT

xcrun actool \
  --compile "$WORK_DIR" \
  --platform macosx \
  --minimum-deployment-target 26.0 \
  --app-icon AppIcon \
  --output-partial-info-plist "$WORK_DIR/icon-info.plist" \
  "$ICON_BUNDLE" >/dev/null

cp "$WORK_DIR/Assets.car" "$ASSETS_CAR_OUTPUT"
cp "$WORK_DIR/AppIcon.icns" "$ICON_OUTPUT"

# Export a 1024px preview outside Resources/ so it is never copied into the app bundle.
sips -s format png "$ICON_OUTPUT" --out "$PREVIEW_OUTPUT" >/dev/null

sips \
  -s format png \
  --resampleHeightWidth 36 36 \
  "$MENU_MASTER" \
  --out "$MENU_OUTPUT" \
  >/dev/null

printf '%s\n%s\n%s\n%s\n' \
  "$ASSETS_CAR_OUTPUT" \
  "$ICON_OUTPUT" \
  "$MENU_OUTPUT" \
  "$PREVIEW_OUTPUT"
