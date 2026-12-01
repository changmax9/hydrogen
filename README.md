# Hydrogen

Hydrogen is a lightweight, local-first file Shelf for macOS 26. It uses AppKit for
nonactivating floating panels and SwiftUI's native Liquid Glass APIs for the
interface.

The app is independently implemented and does not include cloud uploads,
accounts, payments, telemetry, widgets, Control Center controls, or a Share
Extension. System sharing remains available from inside each Shelf.

## Highlights

- Shake-to-create, global shortcuts, menu-bar drop target, and notch drop target
- Nonactivating Shelves across Spaces, full-screen apps, and multiple displays
- Files, folders, text, URLs, images, and asynchronous file promises
- Compact, command-bar, and docked Liquid Glass presentations with Instant Actions
- Stacked previews, Quick Look, outbound dragging, recent and pinned Shelves
- Image resize/convert/compress/metadata removal/stitch/OCR/PDF actions
- ZIP, copy, move, rename, path copy, clipboard, Trash, and system sharing
- Services, App Intents/Shortcuts, file-open events, and `hydrogen://` URLs
- App-wide language selection and a Liquid Glass Settings window

## Build and run

Requirements: Xcode 26 and macOS 26.

```bash
./script/build_and_run.sh
```

Run both the core and app test suites:

```bash
swift test
```

To run the core tests through the shared Xcode scheme:

```bash
xcodebuild \
  -project Hydrogen.xcodeproj \
  -scheme Hydrogen \
  -configuration Debug \
  -derivedDataPath DerivedData \
  CODE_SIGNING_ALLOWED=NO \
  test
```

Build the ad-hoc signed app, DMG, and SHA-256 checksum:

```bash
./script/package_unsigned.sh
```

Release artifacts are written to `dist/release`. The DMG includes Gatekeeper
instructions for the unnotarized build.

## Shortcuts and URLs

- `⌥⇧Space`: new Shelf
- `⌥⇧A`: Shelf from clipboard
- `⌥⇧S`: select a Shelf
- `⌘K`: Command Bar
- Space: Quick Look
- `hydrogen://new`, `hydrogen://clipboard`, `hydrogen://last`, `hydrogen://close-all`

Example Alfred and Raycast scripts are in `Integrations`.

The app is branded as Hydrogen. Internal module names, the bundle identifier, and
the existing Application Support folder retain their original identifiers so
preferences, shelf history, and system permissions continue to work. Links created by earlier versions continue to open the same shelves.

## Working with AI coding tools

Start with the repository's [shared instructions](AGENTS.md) and [maintenance guide](docs/ai-maintenance.md).
For a tool with a configurable project-instructions file, select `AGENTS.md` at the repository root.

## Announcements and software updates

In Settings → About, reopen the current announcement, check for updates, or read the installed version’s release notes offline. Public announcement requests only fetch the Hydrogen feed. Shelf contents stay on the Mac.

Maintainers can [publish or withdraw announcements](docs/announcements.md) and [prepare a signed update](docs/updates.md).
