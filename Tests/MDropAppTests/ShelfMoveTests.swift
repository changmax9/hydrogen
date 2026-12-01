import Foundation
import MDropCore
import Testing
@testable import MDropApp

@MainActor
struct ShelfMoveTests {
    @Test("A missing middle file leaves only that item selected for retry")
    func partiallySuccessfulMove() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let destination = root.appending(path: "destination", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: destination, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: root) }
        let files = ["one", "two", "three"].map { root.appending(path: $0) }
        for url in files { try Data(url.lastPathComponent.utf8).write(to: url) }
        let items = try DragIngestService(stagingDirectory: root).ingest(files.map(DropRepresentation.file))
        try FileManager.default.removeItem(at: files[1])
        let request = ActionRequest(items: items, parameters: ["destination": .url(destination)])
        let result = try await BuiltinActionExecutor().run(.moveTo, request: request)
        #expect(!result.shouldCloseShelf)
        #expect(result.moveFailures.map(\.itemID) == [items[1].id])
        #expect(result.createdFiles.map(\.lastPathComponent) == ["one", "three"])
        let store = ShelfStore(shelf: ShelfRecord(items: items))
        let controller = ShelfActionController()
        controller.apply(result, action: .moveTo, originalItems: items, to: store)
        #expect(store.shelf.items.count == 3)
        #expect(store.errorMessage?.contains("two") == true)
        #expect(store.selectedItemIDs == [items[1].id])

        try Data("two".utf8).write(to: files[1])
        let selected = store.shelf.items.filter { store.selectedItemIDs.contains($0.id) }
        let retry = try await BuiltinActionExecutor().run(.moveTo, request: ActionRequest(
            items: selected, parameters: request.parameters
        ))
        #expect(retry.shouldCloseShelf)
        #expect(retry.moveFailures.isEmpty)
        #expect(try Set(FileManager.default.contentsOfDirectory(atPath: destination.path)) == ["one", "two", "three"])
    }
}
