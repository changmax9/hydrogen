import CoreGraphics
import Testing
@testable import MDropCore

@Suite("Shelf window drag layout")
struct ShelfDragLayoutTests {
    @Test("Compact controls and thumbnail stack stay interactive while bottom pill drags")
    func compactInteractiveRegionsProtectControlsAndFileDrag() {
        let layout = ShelfDragLayout.compact(
            panelSize: CGSize(width: 198, height: 207)
        )

        #expect(layout.isInteractive(CGPoint(x: 23, y: 184)))
        #expect(layout.isInteractive(CGPoint(x: 175, y: 184)))
        #expect(layout.isInteractive(CGPoint(x: 99, y: 105)))
        #expect(!layout.isInteractive(CGPoint(x: 99, y: 20)))
        #expect(!layout.isInteractive(CGPoint(x: 20, y: 100)))
    }

    @Test("Empty shelf protects only its close control")
    func emptyShelfKeepsMostOfItsSurfaceDraggable() {
        let layout = ShelfDragLayout.empty(
            panelSize: CGSize(width: 198, height: 207)
        )

        #expect(layout.isInteractive(CGPoint(x: 23, y: 184)))
        #expect(!layout.isInteractive(CGPoint(x: 99, y: 105)))
    }
}
