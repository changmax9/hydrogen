# Alto local bug and animation audit — 2026-10-25

## Baseline

- Running application: `/Applications/Alto.app`, Alto 0.3.0 (build 6).
- Installed executable matches `dist/Alto.app/Contents/MacOS/Alto` exactly: SHA-256 `8966054135e82ceb486df297a833e7fd50856309b36290e828ae61f07e3b31fc`.
- `codesign --verify --deep --strict /Applications/Alto.app` passed.
- Source checkout: `/Users/maxchang/Documents/MDrop/.worktrees/mdrop-implementation`.
- The checkout already contained uncommitted Alto branding and native menu changes. Those were retained.
- Before the audit fixes, `swift test` passed 156 tests: 35 XCTest tests, 32 Core Swift Testing tests, and 89 App Swift Testing tests. `swift build` also passed.
- A live process sample showed the main thread waiting in the normal AppKit event loop; it did not show a main-thread hang.

## Confirmed defects and fixes

1. **Emptying a shelf during a layout animation could restore a populated layout.** Expand/collapse retained its old target after Delete, Clear Shelf, or an asynchronous removal emptied the shelf. Late fade/frame callbacks could restore `.detail` or `.compact`, and a queued frame animation could leave the empty shelf at detail size. The fix invalidates the obsolete transition and settles the empty frame. The regression covers expansion/collapse, both fade phases, one/multiple items, and standard/reduced-motion timing (16 combinations). Before the fix it recorded 27 failures across those cases.

2. **Open Last Shelf could choose an older pinned shelf.** History is sorted with pinned shelves first, but reopening used the first record. It now chooses the newest closed shelf by timestamp and excludes currently visible shelves.

3. **Duplicate drops reported a false added count.** File deduplication happened during append, while success feedback counted the input before deduplication. Feedback now uses the actual number appended.

4. **Copy Text Content copied RTF control markup.** RTF was treated as a UTF-8 text file. It is now decoded through `NSAttributedString` before copying its plain-text content.

5. **Closing a shelf left Quick Look attached to its owner.** The shared preview panel uses an assign data source. The shelf now releases its own preview data source on close, without closing another shelf's preview or creating a new preview panel during cleanup.

6. **Command Bar did not receive typing after Cmd+K.** Live UI testing and a native responder test confirmed that the nonactivating Shelf panel kept its container as first responder after presenting the search field. Clicking the field manually worked. The repair uses a narrow native search-field bridge and a focus request for each presentation, including reopening when SwiftUI reuses an outgoing overlay.

## Verification limits

- Native UI automation timed out while Alto had no visible Shelf. Access succeeded after the user opened an empty Shelf; the live checks are recorded below.
- Automated native-view tests can verify transition completion, geometry, and lifecycle state. They do not establish subjective animation smoothness or rule out every visual artifact on the user's current display.
- The initial audit retained the installed/running app as its baseline. The follow-up installation below applies the fixes to `/Applications/Alto.app`.

## Validation of the first five fixes

- `swift test`: passed all 163 test definitions (35 XCTest, 33 Core Swift Testing, 95 App Swift Testing), including the parameterized animation test's 16 cases. Log: `/tmp/alto-audit-final-test.log`.
- `swift build`: passed. Log: `/tmp/alto-audit-final-build.log`.
- Xcode Release application build: passed with `CODE_SIGNING_ALLOWED=NO`, reusing the existing Sparkle 2.9.2 cache and disabling package updates. Log: `/tmp/alto-audit-release-build-cached.log`.
- The initial fresh-cache Release attempt could not reach GitHub; it was stopped and replaced by the successful cached-dependency build.
- `git diff --check`: passed.
- Animation regression evidence: `/tmp/alto-layout-mutation-before.log` (27 issues before the fix), `/tmp/alto-layout-mutation-after.log` (all 16 cases passed after the fix).
- Quick Look regression evidence: `/tmp/alto-quicklook-red.log` (2 failures before cleanup), `/tmp/alto-quicklook-green.log` (all 3 tests passed after cleanup).
- The initial audit did not install, bump the version, commit, or publish. The user's follow-up to continue authorized the local installation below.

## First local installation (five fixes)

- Backed up the old signed app, Shelf archive, and exported preferences to `/Users/maxchang/Library/Application Support/MDrop/Backups/audit-20261025-160447`.
- Signed the fixed Release app and embedded frameworks using the existing local ad hoc signing setup and designated requirement `identifier "com.maxchang.MDrop"`.
- Replaced `/Applications/Alto.app`, updated `dist/Alto.app`, and launched the new installed executable (PID 77883 at verification).
- Installed and dist executable SHA-256: `2fde5413083db0d896c15878151991eb3fab51a00dac8edde13a7b387b3c2366`. Both embedded framework binaries also match between installed and dist.
- Installed deep/strict signature verification passed. Identity and version remain Alto 0.3.0 (build 6).
- The Shelf archive remained identical after launch: zero visible shelves and all 10 recent shelves preserved.
- Verified all eight localization bundles are included: English, Simplified Chinese, Traditional Chinese, Japanese, Spanish, French, Portuguese, and Russian.
- Native binding of the installed menu bar application and SystemUIServer still timed out. The browser rejected the `alto://new` URL because it allows only HTTP/HTTPS. No alternate route was used to bypass that browser restriction. The user was asked to open a Shelf from Alto's native menu so visual checking can proceed.
- No commit or public release was created.

## Live Shelf checks after the user opened a window

- Native UI access succeeded once the user opened an empty Shelf from Alto's menu.
- Added eight disposable text items through the app's paste action, checking Chinese/English text and deliberately long titles.
- Inspected compact, one-item detail, three-item detail, eight-item grid and list layouts. Captured frames showed intact rounded glass corners, separated controls, and expected truncation without overlapping text or bottom-edge clipping.
- Sent six rapid Tab toggles. The Shelf settled in a complete compact layout without remaining in an empty intermediate state.
- Expanded and immediately removed the temporary items. The Shelf settled back to the correct empty size (198 by 207 points), exercising the repaired animation race on the installed app.
- Removed all eight temporary items and left the user's originally empty Shelf open. The ten-entry recent history remained identical to the pre-test archive.
- Found one additional live issue: Cmd+K displayed Command Bar without focusing its text field; typing was ignored until the field was clicked. A native first-responder regression also reproduced this with a key Shelf panel, independently of computer-use focus behavior. The focused repair was completed and installed as recorded below.
- These checks inspect captured frames and settled state; no high-frame-rate motion recording was captured.

## Final installed build (all six fixes)

- Added `CommandBarSearchField`, a small native responder bridge. `ShelfStore` supplies a new focus request on each false-to-true presentation, so reopening a retained native field also receives focus. Query state stays in SwiftUI; no application activation policy changed.
- Native regression covers opening/reopening, retained queries, English/Chinese replacement, and selection/deletion without removing Shelf items. Original failure: `/tmp/alto-commandbar-focus-before.log`. Focused repair plus existing interaction tests: all 25 passed in `/tmp/alto-commandbar-focus-after.log`.
- Full `swift test`: all 164 test definitions passed (35 XCTest, 33 Core Swift Testing, 96 App Swift Testing), including the 16 animation combinations. Log: `/tmp/alto-commandbar-final-test.log`.
- `swift build`: passed. Log: `/tmp/alto-commandbar-final-build.log`.
- Xcode Release build: passed. Log: `/tmp/alto-commandbar-release-build.log`.
- Signed, installed, and launched `/Applications/Alto.app` again. Deep/strict verification passed. Installed and dist executable SHA-256: `13eb0a61a6b64e7a9c94c6ac6c19f556658efa714799c4637a9cfdb5d5f6e7db`. Both embedded framework binaries also match dist.
- Version remains Alto 0.3.0 (build 6). Installed process PID at verification: 81887.
- Live verification: Cmd+K automatically focused the search field; English typing updated its query without clicking the field. Chinese pasted into the same field filtered the result to `复制文本内容`. Escape followed by Cmd+K restored focus with the retained query selected. Backspace cleared only the query and preserved the Shelf item.
- Direct Chinese `typeText` did not generate text through the computer-use keyboard path; Chinese paste and the native Unicode regression both passed. This was treated as an automation input limitation, without further production changes.
- Removed the final disposable test item and left the user's original Shelf open and empty. All ten recent Shelf records remain identical to the original archive.
- The original app and pre-focus-fix app are retained in `/Users/maxchang/Library/Application Support/MDrop/Backups/audit-20261025-160447` with archive/preferences backups.
- Final `git diff --check`: passed. No public release or commit was created.
