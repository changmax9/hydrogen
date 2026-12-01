import AppKit
import MDropCore
import Testing
@testable import MDropApp

@MainActor
@Suite("Shelf history and import feedback")
struct ShelfCoordinatorBehaviorTests {
    @Test("Open Last Shelf follows closing time rather than pinned ordering")
    func newestClosedShelfIgnoresPinOrder() throws {
        let olderPinned = ShelfRecord(
            name: "Pinned",
            isPinned: true,
            modifiedAt: Date(timeIntervalSince1970: 100)
        )
        let newest = ShelfRecord(
            name: "Last closed",
            modifiedAt: Date(timeIntervalSince1970: 200)
        )

        #expect(ShelfCoordinator.lastClosedShelf(
            in: [olderPinned, newest], visibleShelfIDs: []
        )?.id == newest.id)
        #expect(ShelfCoordinator.lastClosedShelf(
            in: [olderPinned, newest], visibleShelfIDs: [newest.id]
        )?.id == olderPinned.id)
        #expect(ShelfCoordinator.lastClosedShelf(
            in: [olderPinned, newest],
            visibleShelfIDs: [olderPinned.id, newest.id]
        ) == nil)
    }

    @Test("Consecutive drags append to the visible shelf at that location")
    func reuseShelfDuringConsecutiveDrags() async throws {
        _ = NSApplication.shared
        let screen = try #require(NSScreen.main?.visibleFrame)
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let coordinator = ShelfCoordinator(archiveURL: directory.appending(path: "shelves.json"),
                                          stagingDirectory: directory)
        defer { coordinator.closeAll() }
        let point = CGPoint(x: screen.minX + 115, y: screen.midY)
        coordinator.presentShelfForDrag(at: point)
        let id = try #require(coordinator.shelvesForMenu().first?.id)
        coordinator.presentShelfForDrag(at: point, with: [.text("first")])
        for _ in 0..<100 where coordinator.shelvesForMenu().first?.items.count != 1 {
            try await Task.sleep(for: .milliseconds(10))
        }
        coordinator.presentShelfForDrag(at: point, with: [.text("second")])
        for _ in 0..<100 where coordinator.shelvesForMenu().first?.items.count != 2 {
            try await Task.sleep(for: .milliseconds(10))
        }
        let shelves = coordinator.shelvesForMenu()
        #expect(shelves.map(\.id) == [id])
        #expect(shelves.first?.items.map(\.displayName) == ["first", "second"])
        coordinator.presentShelfForDrag(at: CGPoint(x: screen.maxX - 115, y: point.y))
        #expect(coordinator.shelvesForMenu().count == 2)
        coordinator.createShelf(at: point)
        #expect(coordinator.shelvesForMenu().count == 3)
    }

    @Test("Duplicate file drops report only items actually added")
    func duplicateImportCount() {
        let file = ShelfItemRecord(
            payload: .file(FileReference(url: URL(filePath: "/tmp/Hydrogen-duplicate.txt"))),
            displayName: "Hydrogen-duplicate.txt"
        )
        let duplicate = ShelfItemRecord(
            payload: file.payload,
            displayName: file.displayName
        )
        let store = ShelfStore(shelf: ShelfRecord(items: [file]))

        store.beginImport()
        let duplicateCount = store.append([duplicate])
        store.confirmDrop(count: duplicateCount)
        store.endImport()
        #expect(duplicateCount == 0)
        #expect(store.dropReceipt == nil)
        #expect(store.shelf.items.count == 1)

        store.beginImport()
        let addedCount = store.append([duplicate, .text("New content")])
        store.confirmDrop(count: addedCount)
        store.endImport()
        #expect(addedCount == 1)
        #expect(store.dropReceipt?.count == 1)
        #expect(store.shelf.items.count == 2)
    }
}
