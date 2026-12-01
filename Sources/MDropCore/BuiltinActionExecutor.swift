import AppKit
import Foundation
import Darwin

public enum ActionExecutionError: LocalizedError, Sendable {
    case missingParameter(String)
    case unsupportedAction(BuiltinActionID)
    case noCompatibleItems
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case let .missingParameter(name):
            "Missing action parameter: \(name)"
        case let .unsupportedAction(action):
            "The \(action.rawValue) action must be presented by the app."
        case .noCompatibleItems:
            "The selected items are not compatible with this action."
        case let .commandFailed(message):
            message
        }
    }
}

public struct BuiltinActionExecutor: Sendable {
    private let archiveTool: URL

    public init() {
        archiveTool = URL(filePath: "/usr/bin/ditto")
    }

    init(archiveTool: URL) {
        self.archiveTool = archiveTool
    }

    public func run(
        _ action: BuiltinActionID,
        request: ActionRequest,
        progress: @escaping @Sendable (Double) -> Void = { _ in }
    ) async throws -> ActionResult {
        switch action {
        case .copyText:
            return try copyText(from: request.items)
        case .copyPath:
            return copyPaths(from: request.items)
        case .copyTo:
            return try transfer(request, movesItems: false, progress: progress)
        case .moveTo:
            return try transfer(request, movesItems: true, progress: progress)
        case .rename:
            return try rename(request)
        case .moveToTrash:
            return try trash(request.items, progress: progress)
        case .createArchive:
            return try createArchive(request, progress: progress)
        case .resizeImages,
             .convertImages,
             .compressImages,
             .removeImageMetadata,
             .stitchImages,
             .extractText,
             .createPDF:
            return try ImageActionProcessor().run(
                action,
                request: request,
                progress: progress
            )
        case .systemShare:
            throw ActionExecutionError.unsupportedAction(action)
        }
    }

    private func copyText(from items: [ShelfItemRecord]) throws -> ActionResult {
        let parts = try items.compactMap { item -> String? in
            switch item.payload {
            case let .text(value):
                return value
            case let .url(url):
                return url.absoluteString
            case .file where item.containsText:
                guard let url = item.fileURL else { return nil }
                if url.pathExtension.lowercased() == "rtf" {
                    let data = try Data(contentsOf: url)
                    guard let text = NSAttributedString(
                        rtf: data,
                        documentAttributes: nil
                    )?.string else {
                        throw ActionExecutionError.noCompatibleItems
                    }
                    return text
                }
                return try String(contentsOf: url, encoding: .utf8)
            case .file:
                return nil
            }
        }
        guard !parts.isEmpty else {
            throw ActionExecutionError.noCompatibleItems
        }
        return ActionResult(clipboardText: parts.joined(separator: "\n"))
    }

    private func copyPaths(from items: [ShelfItemRecord]) -> ActionResult {
        let paths = items.compactMap(\.fileURL).map(\.path)
        return ActionResult(clipboardText: paths.joined(separator: "\n"))
    }

    private func transfer(
        _ request: ActionRequest,
        movesItems: Bool,
        progress: @escaping @Sendable (Double) -> Void
    ) throws -> ActionResult {
        guard case let .url(destinationDirectory)? = request.parameters["destination"] else {
            throw ActionExecutionError.missingParameter("destination")
        }

        let files = request.items.compactMap { item in item.fileURL.map { (item, $0) } }
        guard !files.isEmpty else { throw ActionExecutionError.noCompatibleItems }

        var result = ActionResult()
        for (index, entry) in files.enumerated() {
            let (item, source) = entry
            let destination = uniqueDestination(for: source.lastPathComponent, in: destinationDirectory)
            do {
                if movesItems {
                    try FileManager.default.moveItem(at: source, to: destination)
                } else {
                    try FileManager.default.copyItem(at: source, to: destination)
                }
                result.createdFiles.append(destination)
            } catch {
                guard movesItems else { throw error }
                result.moveFailures.append(MoveFailure(
                    itemID: item.id, filename: item.displayName, reason: error.localizedDescription
                ))
            }
            progress(Double(index + 1) / Double(files.count))
        }
        result.shouldCloseShelf = movesItems && result.moveFailures.isEmpty
        return result
    }

    private func rename(_ request: ActionRequest) throws -> ActionResult {
        guard let source = request.items.compactMap(\.fileURL).first else {
            throw ActionExecutionError.noCompatibleItems
        }
        guard case let .string(name)? = request.parameters["name"] else {
            throw ActionExecutionError.missingParameter("name")
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let safeName = URL(filePath: trimmedName).lastPathComponent
        guard !safeName.isEmpty, safeName != ".", safeName != ".." else {
            throw ActionExecutionError.missingParameter("name")
        }
        if safeName == source.lastPathComponent {
            return ActionResult(createdFiles: [source])
        }
        let destination = uniqueDestination(
            for: safeName,
            in: source.deletingLastPathComponent()
        )
        try FileManager.default.moveItem(at: source, to: destination)
        return ActionResult(createdFiles: [destination])
    }

    private func trash(
        _ items: [ShelfItemRecord],
        progress: @escaping @Sendable (Double) -> Void
    ) throws -> ActionResult {
        let urls = items.compactMap(\.fileURL)
        guard !urls.isEmpty else {
            throw ActionExecutionError.noCompatibleItems
        }
        for (index, url) in urls.enumerated() {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            progress(Double(index + 1) / Double(urls.count))
        }
        return ActionResult(shouldCloseShelf: true)
    }

    private func createArchive(
        _ request: ActionRequest,
        progress: @escaping @Sendable (Double) -> Void
    ) throws -> ActionResult {
        guard case let .url(destination)? = request.parameters["destination"] else {
            throw ActionExecutionError.missingParameter("destination")
        }
        guard !request.items.isEmpty else {
            throw ActionExecutionError.noCompatibleItems
        }

        let staging = FileManager.default.temporaryDirectory
            .appending(path: "Hydrogen-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: staging) }

        for (index, item) in request.items.enumerated() {
            switch item.payload {
            case .file:
                guard let source = item.fileURL else {
                    throw ActionExecutionError.noCompatibleItems
                }
                let target = uniqueDestination(
                    for: source.lastPathComponent,
                    in: staging
                )
                try FileManager.default.copyItem(at: source, to: target)
            case let .text(value):
                let target = uniqueDestination(for: "Text \(index + 1).txt", in: staging)
                try Data(value.utf8).write(to: target)
            case let .url(url):
                let target = uniqueDestination(for: "Link \(index + 1).txt", in: staging)
                try Data(url.absoluteString.utf8).write(to: target)
            }
            progress(Double(index + 1) / Double(request.items.count + 1))
        }

        // Keep the finished archive on the destination volume so rename commits in one step.
        let outputDirectory = try FileManager.default.url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: destination, create: true
        )
        defer { try? FileManager.default.removeItem(at: outputDirectory) }
        let output = outputDirectory.appending(path: "Archive.zip")
        let process = Process()
        process.executableURL = archiveTool
        process.arguments = [
            "-c", "-k", "--sequesterRsrc", "--keepParent",
            staging.path,
            output.path
        ]
        let errorPipe = Pipe()
        process.standardError = errorPipe
        try process.run()
        let data = errorPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw ActionExecutionError.commandFailed(
                String(decoding: data, as: UTF8.self)
            )
        }
        guard Darwin.rename(output.path, destination.path) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno),
                          userInfo: [NSFilePathErrorKey: destination.path])
        }
        progress(1)
        return ActionResult(createdFiles: [destination])
    }

    private func uniqueDestination(for filename: String, in directory: URL) -> URL {
        let preferred = directory.appending(path: filename)
        guard FileManager.default.fileExists(atPath: preferred.path) else {
            return preferred
        }

        let pathExtension = preferred.pathExtension
        let stem = preferred.deletingPathExtension().lastPathComponent
        var index = 2
        while true {
            let candidateName = pathExtension.isEmpty
                ? "\(stem) \(index)"
                : "\(stem) \(index).\(pathExtension)"
            let candidate = directory.appending(path: candidateName)
            if !FileManager.default.fileExists(atPath: candidate.path) {
                return candidate
            }
            index += 1
        }
    }
}
