import AppKit
@preconcurrency import Quartz
import Testing
@testable import MDropApp

@MainActor
@Suite("Quick Look lifecycle", .serialized)
struct QuickLookControllerTests {
    @Test("Closing an unused preview does not create a shared panel")
    func unusedPreviewDoesNotCreatePanel() {
        let existed = QLPreviewPanel.sharedPreviewPanelExists()
        QuickLookController().close()
        #expect(QLPreviewPanel.sharedPreviewPanelExists() == existed)
    }

    @Test("Closing a preview detaches its unretained data source")
    func closingOwnedPreviewClearsDataSource() throws {
        _ = NSApplication.shared
        let panel = try #require(QLPreviewPanel.shared())
        let controller = QuickLookController()
        panel.dataSource = controller
        defer {
            panel.dataSource = nil
            panel.orderOut(nil)
        }

        controller.close()

        #expect(panel.dataSource == nil)
        #expect(!panel.isVisible)
    }

    @Test("Closing one shelf preserves another shelf's active preview")
    func closingDifferentPreviewPreservesDataSource() throws {
        _ = NSApplication.shared
        let panel = try #require(QLPreviewPanel.shared())
        let previousController = QuickLookController()
        let activeController = QuickLookController()
        panel.dataSource = activeController
        defer {
            panel.dataSource = nil
            panel.orderOut(nil)
        }

        previousController.close()

        #expect(panel.dataSource === activeController)
        activeController.close()
        #expect(panel.dataSource == nil)
    }
}
