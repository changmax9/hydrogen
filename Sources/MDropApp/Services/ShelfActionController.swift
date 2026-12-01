import AppKit
import MDropCore

@MainActor
final class ShelfActionController {
    private var runningActionID: UUID?
    private let executor = BuiltinActionExecutor()
    private let ingestService = DragIngestService(stagingDirectory: AppPaths.staging)

    func run(
        _ action: BuiltinActionID,
        store: ShelfStore,
        panel: NSPanel,
        onChange: @escaping () -> Void,
        onClose: @escaping () -> Void,
        presetParameters: [String: ActionParameterValue]? = nil
    ) {
        guard store.actionProgress == nil else { return }
        let items = selectedItems(in: store)
        guard !items.isEmpty else { return }

        if action == .systemShare {
            presentSharePicker(items: items, from: panel)
            return
        }

        var parameters = presetParameters ?? [:]
        switch action {
        case .copyTo, .moveTo:
            guard let directory = chooseDirectory(relativeTo: panel) else { return }
            parameters["destination"] = .url(directory)
        case .createArchive:
            guard let destination = chooseArchiveDestination(relativeTo: panel) else { return }
            parameters["destination"] = .url(destination)
        case .rename:
            guard let name = requestName(relativeTo: panel, initial: items[0].displayName) else { return }
            parameters["name"] = .string(name)
        case .resizeImages:
            parameters["width"] = parameters["width"] ?? .integer(1600)
            parameters["height"] = parameters["height"] ?? .integer(1600)
        case .compressImages:
            parameters["quality"] = parameters["quality"] ?? .double(0.72)
        case .convertImages:
            parameters["format"] = parameters["format"] ?? .string("png")
        default:
            break
        }

        let actionID = UUID()
        runningActionID = actionID
        store.actionProgress = 0
        store.cancelAction = nil
        Task {
            defer { runningActionID = nil }
            do {
                let result = try await executor.run(
                    action,
                    request: ActionRequest(items: items, parameters: parameters),
                    progress: { value in
                        Task { @MainActor in
                            guard self.runningActionID == actionID else { return }
                            store.actionProgress = value
                        }
                    }
                )
                apply(result, action: action, originalItems: items, to: store)
                store.actionProgress = nil
                store.cancelAction = nil
                store.isCommandBarPresented = false
                onChange()
                if result.shouldCloseShelf, !store.shelf.isPinned {
                    onClose()
                }
            } catch {
                store.actionProgress = nil
                store.cancelAction = nil
                store.errorMessage = error.localizedDescription
            }
        }
    }

    private func selectedItems(in store: ShelfStore) -> [ShelfItemRecord] {
        if store.selectedItemIDs.isEmpty {
            return store.shelf.items
        }
        return store.shelf.items.filter { store.selectedItemIDs.contains($0.id) }
    }

    func apply(
        _ result: ActionResult,
        action: BuiltinActionID,
        originalItems: [ShelfItemRecord],
        to store: ShelfStore
    ) {
        if let clipboardText = result.clipboardText {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(clipboardText, forType: .string)
        }

        let failedIDs = Set(result.moveFailures.map(\.itemID))
        if action == .moveTo || action == .rename || action == .moveToTrash {
            let completed = Set(originalItems.map(\.id)).subtracting(failedIDs)
            if !completed.isEmpty { store.remove(completed) }
        }

        if !result.createdFiles.isEmpty {
            let newItems = try? ingestService.ingest(result.createdFiles.map(DropRepresentation.file))
            store.append(newItems ?? [])
        }
        if !result.moveFailures.isEmpty {
            store.selectedItemIDs = failedIDs.intersection(store.shelf.items.map(\.id))
            let summary = AppLocalization.format(
                "Moved: %lld. Still to move: %lld.", result.createdFiles.count, failedIDs.count
            )
            let details = result.moveFailures.map { "\($0.filename) — \($0.reason)" }
            store.errorMessage = ([summary] + details).joined(separator: "\n")
        }
    }

    private func presentSharePicker(items: [ShelfItemRecord], from panel: NSPanel) {
        let sharingItems: [Any] = items.compactMap { item in
            switch item.payload {
            case .file: item.fileURL
            case let .text(value): value
            case let .url(url): url
            }
        }
        guard let contentView = panel.contentView, !sharingItems.isEmpty else { return }
        NSSharingServicePicker(items: sharingItems).show(
            relativeTo: contentView.bounds,
            of: contentView,
            preferredEdge: .minY
        )
    }

    private func chooseDirectory(relativeTo panel: NSPanel) -> URL? {
        let picker = NSOpenPanel()
        picker.canChooseFiles = false
        picker.canChooseDirectories = true
        picker.allowsMultipleSelection = false
        picker.prompt = AppLocalization.string("Choose")
        return picker.runModal() == .OK ? picker.url : nil
    }

    private func chooseArchiveDestination(relativeTo panel: NSPanel) -> URL? {
        let picker = NSSavePanel()
        picker.allowedContentTypes = [.zip]
        picker.nameFieldStringValue = "Hydrogen Archive.zip"
        return picker.runModal() == .OK ? picker.url : nil
    }

    private func requestName(relativeTo panel: NSPanel, initial: String) -> String? {
        let alert = NSAlert()
        alert.messageText = AppLocalization.string("Rename Item")
        alert.informativeText = AppLocalization.string(
            "Enter a new file name."
        )
        alert.addButton(
            withTitle: AppLocalization.string("Rename")
        )
        alert.addButton(
            withTitle: AppLocalization.string("Cancel")
        )
        let field = NSTextField(string: initial)
        field.frame = NSRect(x: 0, y: 0, width: 280, height: 24)
        alert.accessoryView = field
        return alert.runModal() == .alertFirstButtonReturn ? field.stringValue : nil
    }
}

extension BuiltinActionID {
    var displayTitle: String {
        switch self {
        case .systemShare: AppLocalization.string("Share…")
        case .resizeImages: AppLocalization.string("Resize Images")
        case .convertImages: AppLocalization.string("Convert to PNG")
        case .compressImages: AppLocalization.string("Compress Images")
        case .removeImageMetadata:
            AppLocalization.string("Remove Metadata")
        case .stitchImages: AppLocalization.string("Stitch Images")
        case .extractText: AppLocalization.string("Extract Text")
        case .createPDF: AppLocalization.string("Create PDF")
        case .copyText: AppLocalization.string("Copy Text Content")
        case .createArchive:
            AppLocalization.string("Create ZIP Archive…")
        case .copyTo: AppLocalization.string("Copy to…")
        case .moveTo: AppLocalization.string("Move to…")
        case .rename: AppLocalization.string("Rename…")
        case .copyPath: AppLocalization.string("Copy Path")
        case .moveToTrash: AppLocalization.string("Move to Trash")
        }
    }

    var symbolName: String {
        switch self {
        case .systemShare: "square.and.arrow.up"
        case .resizeImages: "arrow.up.left.and.arrow.down.right"
        case .convertImages: "arrow.triangle.2.circlepath"
        case .compressImages: "arrow.down.right.and.arrow.up.left"
        case .removeImageMetadata: "eye.slash"
        case .stitchImages: "rectangle.3.group"
        case .extractText: "text.viewfinder"
        case .createPDF: "doc.richtext"
        case .copyText: "doc.text.fill"
        case .createArchive: "archivebox.fill"
        case .copyTo: "square.fill.on.square"
        case .moveTo: "arrow.up.right.square.fill"
        case .rename: "pencil.circle.fill"
        case .copyPath: "terminal.fill"
        case .moveToTrash: "trash.fill"
        }
    }
}
