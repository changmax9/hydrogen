---
name: Hydrogen
platform: macOS 26+
theme: adaptive-liquid-glass
accent:
  hydrogen-dark: "#66C7FC"
  hydrogen-light: "#1C7AC7"
  mint-dark: "#63DEBD"
  mint-light: "#1A8A70"
  cobalt-dark: "#7094F0"
  cobalt-light: "#385CBD"
  iris-dark: "#9C82E6"
  iris-light: "#614CAD"
  terracotta-dark: "#D68569"
  terracotta-light: "#A35742"
  slate-dark: "#94A6BD"
  slate-light: "#52637D"
  graphite-dark: "rgba(255,255,255,0.76)"
  graphite-light: "rgba(0,0,0,0.64)"
typography:
  ui-family: "SF Pro Rounded (.design(.rounded))"
  code-family: "SF Mono (.design(.monospaced))"
radius:
  card: 16
  control: 12
  badge: 8
  identity: 14
---

# Hydrogen Design & Engineering Contract

## Request Anchor

- **Original request:** Rename Alto to Hydrogen, reconstruct the icon and brand assets, lightweight the app, and redesign the Settings window by learning from Nexora's Glass language.
- **Audience:** macOS 26+ users who keep a zero-chrome floating file shelf on hand across Spaces and displays.
- **Must-preserve constraints:** Retain `com.maxchang.MDrop` bundle ID, `Application Support/MDrop` persistence, internal module names (`MDropCore`, `MDropApp`), legacy `alto://` and `mdrop://` URL schemes alongside `hydrogen://`, 8-language localization (`en`, `zh-Hans`, `zh-Hant`, `ja`, `fr`, `ru`, `es`, `pt`), and full accessibility (`Reduce Transparency`, `Reduce Motion`, `Increased Contrast`, `Show Borders`).

## OKF Preflight & Decision Bindings

| Reference | Decision | Artifact target | Verification |
| --- | --- | --- | --- |
| `branch-brand-system.md` | Establish Hydrogen's sibling-studio identity to Nexora: glacial hydrogen-blue Liquid Glass pillars over an obsidian molecular bond + proton core, paired with a pixel-snapped 36x36 monochrome menu bar template | `Assets/AppIcon.icon`, `Assets/Brand/HydrogenMenuBarTemplate.svg`, `script/generate_brand_assets.sh`, `Sources/MDropApp/Support/BrandAssets.swift` | Visual render check of compiled `HydrogenIcon-preview.png` & `HydrogenMenuBarTemplate.png`, `BrandAssetTests` |
| `necessary-design-judgment.md` | Delete heavy `NavigationSplitView` chrome, double card borders, and noisy per-row square icon badges; keep one continuous glass canvas, titled `SettingsGroup` cards, and tactile Nexora controls | `Sources/MDropApp/Views/Settings/HydrogenGlassSystem.swift`, `SettingsView.swift`, `SettingsComponents.swift`, `ShelfSettingsView.swift`, `GeneralSettingsView.swift`, `AboutSettingsView.swift` | Rendered Settings window screenshot inspection, `SettingsConfigurationTests`, `SettingsBehaviorTests` |
| `motion-language.md` | Establish Apple-native Liquid Glass Shelf UI and tactile spring microinteractions across buttons, empty drop pocket, hover-fanning stack, drop receipt confirmation, Instant Actions rail, Command Bar, Docked strip, and Customization popover | `Sources/MDropApp/Views/ShelfControlButtonStyle.swift`, `ShelfView.swift`, `CompactStackedShelfView.swift`, `ShelfDropFeedbackView.swift`, `ShelfThumbnailView.swift`, `ShelfMarqueeText.swift`, `InstantActionsRailView.swift`, `ShelfCustomizationView.swift`, `ShelfPanelController.swift`, `NotchDropController.swift` | Static Swift 6 / invariant audit (live `swift test` + Release build pending workspace switch to `/Users/maxchang/Documents/Hydrogen`) |
| `quality-gates.md` | Preserve contrast tokens across dark/light modes, 40pt hit targets on toggles, keyboard arrow/Escape navigation on popovers, 8-language parity, and Release stripped builds | `Resources/Localizable.xcstrings`, `Hydrogen.xcodeproj/project.pbxproj`, `script/build_and_run.sh` | `LocalizationCatalogTests`, full `swift test`, Release `Hydrogen.app` build, signature & bundle size audit |

## Brand Identity & Iconography

- **Visual memory feature:** Sculpted architectural **H** formed by two luminous glacial-blue Liquid Glass squircle pillars (`#C2F6FF -> #58C2FF -> #2B92FF`, `glass: true`, `specular: true`, `refractivity`, `translucency`) floating in front of an obsidian graphite horizontal bond and central Hydrogen proton (`#1B232E`) on an ice-porcelain plate (`#FEFFFF -> #F0F7FE`).
- **Pipeline:** `Assets/AppIcon.icon` is compiled with `xcrun actool` into `Resources/Assets.car` and `Resources/AppIcon.icns`, referenced by both `CFBundleIconFile = AppIcon` and `CFBundleIconName = AppIcon`. Previews and source SVGs stay under `Assets/` so they are never shipped in `Hydrogen.app/Contents/Resources`.
- **Menu bar mark:** `Resources/HydrogenMenuBarTemplate.png` (36x36 px @2x for 18x18 pt template) plus a matching `NSBezierPath` fallback in `BrandAssets.swift`.

## Settings Glass Architecture (Learned from Nexora)

- **Unified canvas:** Borderless transparent `NSWindow` with dual-layer `NSGlassEffectView` (`HydrogenWindowGlassBackground`: `.clear` base + `.regular` blended by `glassBlurStrength` 0%–100%, opaque fallback under Reduce Transparency).
- **Navigation rail:** 200pt borderless left rail with a single persistent spring-animated Liquid Glass capsule indicator (`.glassEffect(.regular.tint(accent.opacity(0.22)).interactive(!reduceMotion), in: .capsule)`) and bottom `Hydrogen` version badge.
- **Surfaces & controls:** `HydrogenTileGlassSurface` + `HydrogenGlassCard` (single hairline border, subtle hover lift/brightness/stroke), `SettingsGroup` (symbol + `.rounded` bold header), `HydrogenLiquidToggle` (52x30 capsule with 40pt hit target and hover 3D tilt), `HydrogenPillSegment` (`matchedGeometryEffect` spring pill), `HydrogenAccentColorPicker` (7 dark/light calibrated swatches), `HydrogenLiquidActionButton`, and keyboard-navigable `SettingsGlassPicker`.
- **Typography:** `.rounded` geometric UI hierarchy (`23pt` page title, `13pt` group header, `12.5pt` row label, `11pt` helper text) paired with `.monospaced` / `.monospacedDigit()` for percentages, shortcut caps, and version numbers.

## Main Floating Shelf UI & Motion Strategy

- **Unified brand propagation:** `ShelfPanelController`, `NotchDropController`, `ShelfView`, `InstantActionsRailView`, and `ShelfCustomizationView` synchronize `NSAppearance` and calibrated `HydrogenAccent` colors directly from `AppPreferences`, so Light/Dark mode and accent color selections unify Settings and every floating shelf surface.
- **Motion purpose:** Immediate tactile feedback (`press`, `hover`, `window drag`, `drop target`, `drop receipt`) and spatial continuity (`entrance`, `stack fan`, `Instant Actions reveal`, `Command Bar`). Zero decorative idle loops.
- **Motion budget:** Component-level microinteractions (`80–300 ms`), respecting `ShelfMotionProfile.reference` durations and zero-overshoot outer glass bounds (so AppKit's `masksToBounds` corner mask never clips).
- **Primary motion focus:**
  - **Controls (`ShelfControlButtonStyle`, `ShelfCircleControlLabel`, `ShelfCircleMenu`):** Immediate pointer-down compression (`0.90×`, `.spring(response: 0.18, dampingFraction: 0.68)`), spring hover lift (`1.055×`, `-1pt y`, `.spring(response: 0.24, dampingFraction: 0.74)`), and optical `ShelfSpecularRim` brightening while hit targets stay stationary.
  - **Floating Shelf shell (`ShelfView`, `ShelfWindowDragSurfaceView`):** Critically damped spring entrance (`0.94×` + `+5pt y` -> `1.0×` over `0.24s`, `bounce: 0`), gentle close contraction (`0.93×`), subtle drag-window compression (`0.992×`) + brighter specular rim + continuous `20 -> 36pt` top grabber with cubic ease-out (`0.22, 1.0, 0.36, 1.0`).
  - **Empty Drop Surface (`EmptyShelfView`):** Pure borderless Liquid Glass slab with hover-elevating soft accent `tray.and.arrow.down` medallion and spring-scaled top-left close button (no dashed wireframe boxes).
  - **Apple Liquid Glass Toggle (`HydrogenLiquidToggle`):** Borderless neutral/tinted `50×28` capsule track with pure-white `26×22` pill thumb (both ON and OFF) that stretches into a refractive `.glassEffect(.clear, in: .capsule)` `32×24` liquid droplet on press, direct drag-to-toggle, or click snap.
  - **Compact File Stack (`CompactStackedShelfView`, `ShelfThumbnailView`, `ShelfMarqueeText`):** Hover fanning & elevation of stacked cards (`1.42×` lateral spread, `±3°` fan, `-3.5pt` front card lift, `.spring(duration: 0.30, bounce: 0.22)`), Quick Look rounded-corner thumbnails with crossfade, sculpted mini-document cards for text/URL payloads, floating accent item-count badge (`.contentTransition(.numericText())`), pinned/action-preview aware title capsule with soft horizontal marquee edge fade.
  - **Drop Feedback & Receipt (`ShelfDropFeedbackView`):** Concentric accent drop well with `.symbolEffect(.bounce.down)` medallion + brief floating `✓ +N` glass confirmation pill (`store.dropReceipt`) auto-clearing after `1.6s`.
  - **Instant Actions Rail, Actions Popover, Command Bar, Dock & Customization (`InstantActionsRailView`, `ShelfMenuContent`, `ShelfView`, `ShelfCustomizationView`, `NotchDropController`):** Spring-choreographed bolt-to-4-actions glyph scaling synchronized with `InstantActionGlassView` (with non-zero 8-bit alpha hit zones), custom fixed-width (`244pt`) Nexora-style `ShelfActionsPopoverView` with inline subpages and `180°` rotating menu button, Spotlight-inspired `CommandBarActionRow`, circular glass controls & hover-lifting thumbnails in `DockedShelfView`, `HydrogenLiquidToggle` + `HydrogenControlGlass` in `ShelfCustomizationView`, and hardware-notch-cleared capsule `NotchDropContainerView` backed by `ShakeMonitor` drag-pasteboard change-count gating.
- **Do-not-move zones:** Button hit rects (`ShelfDragLayout` interactive regions), text inputs, and reading labels stay stationary during hover/press; marquee scrolls only on hover when truncated.
- **Reduced-motion & accessibility fallback:** Every spring collapses to `scale = 1`, `offset = 0`, `rotation = 0` with `0.08–0.12s` opacity fades when `reduceShelfMotion`, SwiftUI `accessibilityReduceMotion`, or `NSWorkspace.accessibilityDisplayShouldReduceMotion` is active; `Reduce Transparency` and `Increased Contrast` fall back to opaque backgrounds and high-contrast strokes.
- **Performance risks:** Zero added background timers or continuous loops; all animations operate strictly on GPU transform/opacity layers while keeping `ShelfVisualPolishTests` glass and shadow ceilings intact.

## Necessary Judgment Record

- **Removed or demoted:** Expanded Detail View (`ShelfDetailView`, `ShelfDetailModePicker`, `ShelfDetailModeMotion`, `ShelfFileMetadataLoader` 30s polling, `autoCloseDetail` preference, `Tab` expand shortcut, `ShelfCustomizationButton`), stock `NavigationSplitView` sidebar chrome, redundant double card borders, decorative 30x30 square row badges, dead `ShelfItemRow`/`makeItemProvider` code, unused `Resources/en.lproj` & `Resources/zh-Hans.lproj`, stray 712 KB preview PNG and raw SVGs inside app bundle, and hidden `.worktrees` repo layout (reorganized cleanly into `/Users/maxchang/Documents/Hydrogen`).
- **Must remain:** Compact floating stack shelf (with calm draggable title capsule), edge docking, Instant Actions rail, Command Bar (`⌘K`), Quick Look, Customization popover via shelf menu, 4 wired Settings sections (`Shelf Activation`, `Shelf Interaction`, `General`, `About`), 4 Instant Action slots, 8-language runtime localization, `com.maxchang.MDrop` persistence, and legacy `.detail` archive decoding compatibility (auto-normalized to `.compact`).
- **Care states:** `Reduce Transparency`, `Reduce Motion`, `Increased Contrast`, `Show Borders`, disabled controls (`Sensitivity` when Shake off, `Reset` at default blur, `Check for Updates…` when unavailable), and full keyboard popover navigation (`↑`/`↓`/`Esc`).

## Lightweighting Invariants

1. **Zero Detail View overhead:** No grid/list expansion surface, no 30-second background file/PDF metadata polling, and no detail-expansion resize state. Legacy `.detail` archives normalize automatically to `.compact`.
2. **Zero idle global drag monitoring:** `ShakeMonitor` caches supported drag pasteboard types and `NSPasteboard(name: .drag).changeCount`, caches preferences in memory, and detaches global/local drag monitors when both Shake and Notch Drop are disabled.
3. **Lazy auxiliary windows:** `NotchDropController` allocates its `NSPanel` lazily on first notch hover and reuses a single deadline loop; `ShelfPanelController` allocates `InstantActionsAccessory` lazily only when a shelf has items.
4. **On-demand outside click monitors:** `ShelfPanelController` installs global/local outside mouse-down monitors strictly while Instant Actions is expanded (`isInstantActionsPresented == true`).
5. **Low-overhead thumbnails & localization:** `ThumbnailService` caps cache at 96 items / 20 MB, moves stat off `@MainActor`, and clears on idle; `AppLocalization` caches localized `Bundle` lookups; `CompactStackedShelfView` classifies file/folder labels off the main thread.
6. **Lean Release bundle:** `script/build_and_run.sh` builds `Release` by default with `-Osize`, `DEAD_CODE_STRIPPING = YES`, and `strip -S -x`, excluding preview/source art from `Resources/`.
