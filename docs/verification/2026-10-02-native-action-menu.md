# Native shelf action menu — 2026-10-02

Restored the compact shelf action button to SwiftUI's native macOS `Menu` using the earlier borderless circular control. Open With, More sharing services, and All Actions now use native submenus and action sections. Removed the shelf-only popover state, disclosure groups, and manual scrolling/dismissal code. Existing action callbacks, selection behavior, localization, context menus, and the customization popover are preserved.

The reusable row style remains for the separate settings selection popovers.

Validation:

- `swift build`: passed.
- `swift test --filter 'AppInteractionConfigurationTests|ShelfInteractionParityTests|ShelfVisualPolishTests'`: 40 tests passed, including the AppKit context-menu bridge, share grouping, action deduplication, and clipboard behavior.
- `MDROP_CONFIGURATION=Release ./script/build_and_run.sh --build-only`: Xcode release build passed.
- Installed and launched `/Applications/Alto.app`; deep/strict signature verification passed.
- Installed executable SHA-256 matches `dist/Alto.app`: `8966054135e82ceb486df297a833e7fd50856309b36290e828ae61f07e3b31fc`.
- Previous installed app preserved at `/Users/maxchang/Library/Application Support/MDrop/Backups/Alto-before-native-menu-20261002-154833.app`.

Limitation: native UI automation timed out while reading Alto, including by its exact installed path. Live visual and click-through verification could not be completed.
