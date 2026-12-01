import AppKit
import MDropCore

@MainActor
final class ShelfCoordinator {
    private let repository: ShelfRepository
    private let ingestQueue: DragIngestQueue
    private var panels: [UUID: ShelfPanelController] = [:]
    private var recent: [ShelfRecord] = []
    private var persistenceRevision = 0

    init(archiveURL: URL = AppPaths.archive, stagingDirectory: URL = AppPaths.staging) {
        repository = ShelfRepository(fileURL: archiveURL)
        ingestQueue = DragIngestQueue(service: DragIngestService(stagingDirectory: stagingDirectory))
    }

    func restore() {
        Task {
            do {
                let archive = try await repository.load()
                recent = archive.recent
                for shelf in archive.visible {
                    show(
                        shelf,
                        animatesInitialAppearance: false
                    )
                }
            } catch {
                presentError(error)
            }
        }
    }

    func createShelf(
        at point: CGPoint? = nil,
        with representations: [DropRepresentation] = []
    ) {
        let shelf = ShelfRecord()
        show(
            shelf,
            at: point,
            activatesAsNewShelf: true
        )
        persistVisible()
        guard !representations.isEmpty else { return }

        receive(representations, into: shelf.id)
    }

    func createShelf(with representations: [DropRepresentation]) {
        createShelf(at: nil, with: representations)
    }

    /// A second drag at the same place should land on the shelf already offered there.
    func presentShelfForDrag(at point: CGPoint, with representations: [DropRepresentation] = []) {
        if let proposed = ShelfPanelController.initialFrame(at: point),
           let existing = dropTarget(at: point, proposedFrame: proposed) {
            existing.panel.orderFrontRegardless()
            receive(representations, into: existing.store.shelf.id)
        } else {
            createShelf(at: point, with: representations)
        }
    }

    private func dropTarget(at point: CGPoint, proposedFrame: CGRect) -> ShelfPanelController? {
        let candidates = panels.values.filter {
            $0.panel.isVisible && $0.panel.isOnActiveSpace && !$0.store.isClosing
        }.sorted { $0.panel.orderedIndex < $1.panel.orderedIndex }
        if let underPointer = candidates.first(where: { $0.panel.frame.contains(point) }) {
            return underPointer
        }
        var best: ShelfPanelController?
        var largestOverlap: CGFloat = 0
        for controller in candidates where controller.store.shelf.presentationState != .docked {
            let overlap = controller.panel.frame.intersection(proposedFrame)
            guard !overlap.isNull else { continue }
            let area = overlap.width * overlap.height
            if area > largestOverlap {
                best = controller
                largestOverlap = area
            }
        }
        return best
    }

    func createClipboardShelf() {
        let representations = PasteboardReader.representations(from: .general)
        createShelf(with: representations)
    }

    func receive(_ representations: [DropRepresentation], into shelfID: UUID) {
        guard !representations.isEmpty, let store = panels[shelfID]?.store else { return }
        store.beginImport()
        Task {
            defer { store.endImport() }
            do {
                let items = try await ingestQueue.ingest(representations)
                guard let panel = panels[shelfID] else { return }
                let addedCount = panel.store.append(items)
                panel.store.confirmDrop(count: addedCount)
                panel.refreshSize()
                persistVisible()
            } catch {
                panels[shelfID]?.store.errorMessage = error.localizedDescription
            }
        }
    }

    func close(_ shelfID: UUID) {
        guard let panel = panels.removeValue(forKey: shelfID) else { return }
        var shelf = panel.store.shelf
        shelf.modifiedAt = .now
        panel.close()
        if panels.isEmpty {
            ThumbnailService.shared.clearCache()
        }
        persistenceRevision += 1
        let revision = persistenceRevision
        let visible = panels.values.map(\.store.shelf)
        Task {
            do {
                let archive = try await repository.closeShelf(
                    shelf,
                    visible: visible,
                    revision: revision
                )
                recent = archive.recent
            } catch {
                presentError(error)
            }
        }
    }

    func closeAll() {
        let ids = Array(panels.keys)
        for id in ids {
            close(id)
        }
    }

    func openLastShelf() {
        guard let shelf = Self.lastClosedShelf(
            in: recent,
            visibleShelfIDs: Set(panels.keys)
        ) else { return }
        show(shelf)
        persistVisible()
    }

    static func lastClosedShelf(
        in recent: [ShelfRecord],
        visibleShelfIDs: Set<UUID>
    ) -> ShelfRecord? {
        recent
            .filter { !visibleShelfIDs.contains($0.id) }
            .max { $0.modifiedAt < $1.modifiedAt }
    }

    func shelvesForMenu() -> [ShelfRecord] {
        let visible = panels.values.map(\.store.shelf)
        let visibleIDs = Set(visible.map(\.id))
        let closed = recent.filter { !visibleIDs.contains($0.id) }
        return (visible + closed).sorted {
            if $0.isPinned != $1.isPinned {
                return $0.isPinned
            }
            return $0.modifiedAt > $1.modifiedAt
        }
    }

    func isShelfVisible(_ shelfID: UUID) -> Bool {
        panels[shelfID] != nil
    }

    func openShelf(_ shelfID: UUID) {
        if let panel = panels[shelfID] {
            panel.panel.orderFrontRegardless()
            return
        }
        guard let shelf = recent.first(where: { $0.id == shelfID }) else { return }
        show(shelf)
        persistVisible()
    }

    func selectShelf() {
        let ordered = panels.values.sorted {
            $0.panel.frame.minX < $1.panel.frame.minX
        }
        guard let panel = ordered.first else { return }
        panel.panel.makeKeyAndOrderFront(nil)
    }

    func shelfDidChange(_ shelfID: UUID) {
        panels[shelfID]?.refreshSize()
        persistVisible()
    }

    func visibleFileURLs() -> [URL] {
        panels.values
            .flatMap { $0.store.shelf.items }
            .compactMap(\.fileURL)
    }

    func handle(_ url: URL) {
        switch url.host ?? url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")) {
        case "new":
            createShelf()
        case "clipboard":
            createClipboardShelf()
        case "last":
            openLastShelf()
        case "close-all":
            closeAll()
        default:
            break
        }
    }

    private func show(
        _ shelf: ShelfRecord,
        at point: CGPoint? = nil,
        animatesInitialAppearance: Bool = true,
        activatesAsNewShelf: Bool = false
    ) {
        if let existing = panels[shelf.id] {
            existing.panel.orderFrontRegardless()
            return
        }
        let panel = ShelfPanelController(
            shelf: shelf,
            location: point,
            animatesInitialAppearance: animatesInitialAppearance,
            onDrop: { [weak self] representations in
                self?.receive(representations, into: shelf.id)
            },
            onChange: { [weak self] in
                self?.shelfDidChange(shelf.id)
            },
            onClose: { [weak self] in
                self?.close(shelf.id)
            }
        )
        panels[shelf.id] = panel
        panel.show()
        if Self.shouldActivateShelf(
            isNewShelf: activatesAsNewShelf,
            preferenceEnabled: AppPreferences.activateNewShelves()
        ) {
            panel.panel.makeKeyAndOrderFront(nil)
        }
    }

    static func shouldActivateShelf(
        isNewShelf: Bool,
        preferenceEnabled: Bool
    ) -> Bool {
        isNewShelf && preferenceEnabled
    }

    private func persistVisible() {
        let visible = panels.values.map(\.store.shelf)
        persistenceRevision += 1
        let revision = persistenceRevision
        Task {
            do {
                let archive = try await repository.saveVisible(
                    visible,
                    revision: revision
                )
                recent = archive.recent
            } catch {
                presentError(error)
            }
        }
    }

    private func presentError(_ error: Error) {
        let alert = NSAlert(error: error)
        alert.runModal()
    }
}

private actor DragIngestQueue {
    let service: DragIngestService

    init(service: DragIngestService) {
        self.service = service
    }

    func ingest(
        _ representations: [DropRepresentation]
    ) throws -> [ShelfItemRecord] {
        try service.ingest(representations)
    }
}
