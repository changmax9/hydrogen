import Foundation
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
