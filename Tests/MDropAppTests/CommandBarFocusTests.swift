import AppKit
import MDropCore
import Testing
@testable import MDropApp

@MainActor
@Suite("Command Bar keyboard focus", .serialized)
struct CommandBarFocusTests {
    @Test("Opening and reopening the Command Bar focuses its search editor")
    func commandBarFocusesSearchOnEveryPresentation() async throws {
        _ = NSApplication.shared
        let controller = ShelfPanelController(
            shelf: ShelfRecord(items: [.text("Focus fixture")]),
            location: CGPoint(x: -10_000, y: -10_000),
            animatesInitialAppearance: false,
            onDrop: { _ in }, onChange: {}, onClose: {}
        )
        controller.show()
        controller.panel.makeKeyAndOrderFront(nil)
        defer { controller.close() }
        try await Task.sleep(for: .milliseconds(100))
        controller.store.commandQuery = "Existing query"

        for query in ["copy", "复制"] {
            controller.panel.makeFirstResponder(controller.panel.contentView)
            controller.store.isCommandBarPresented = true
            try await Task.sleep(for: .milliseconds(200))
            controller.panel.contentView?.layoutSubtreeIfNeeded()

            let editor = try #require(controller.panel.firstResponder as? NSTextView)
            #expect(editor.isFieldEditor)
            #expect(editor.string == controller.store.commandQuery)
            editor.selectAll(nil)
            editor.insertText(query, replacementRange: NSRange(location: NSNotFound, length: 0))
            #expect(controller.store.commandQuery == query)

            // Exercise the standard actions behind the editor's Cmd+A and
            // Backspace. Shortcut resolution is covered separately; sending
            // global key events here would race other suites' key windows.
            editor.selectAll(nil)
            #expect(editor.selectedRange().length == query.utf16.count)
            editor.deleteBackward(nil)
            #expect(controller.store.commandQuery.isEmpty)
            #expect(controller.store.shelf.items.count == 1)
            #expect(controller.store.selectedItemIDs.isEmpty)

            controller.store.commandQuery = query
            controller.store.isCommandBarPresented = false
            try await Task.sleep(for: .milliseconds(200))
        }
    }
}
