import AppKit
@preconcurrency import Quartz

@MainActor
final class QuickLookController: NSObject, @preconcurrency QLPreviewPanelDataSource {
    private var URLs: [URL] = []

    func show(_ urls: [URL]) {
        guard !urls.isEmpty, let previewPanel = QLPreviewPanel.shared() else { return }
        URLs = urls
        previewPanel.dataSource = self
        previewPanel.reloadData()
        previewPanel.makeKeyAndOrderFront(nil)
    }

    func close() {
        URLs.removeAll()
        guard QLPreviewPanel.sharedPreviewPanelExists(),
              let previewPanel = QLPreviewPanel.shared(),
              previewPanel.dataSource === self else { return }
        previewPanel.orderOut(nil)
        // Quick Look's dataSource is unretained and must not outlive this shelf.
        previewPanel.dataSource = nil
    }

    func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        URLs.count
    }

    func previewPanel(
        _ panel: QLPreviewPanel!,
        previewItemAt index: Int
    ) -> (any QLPreviewItem)! {
        URLs[index] as NSURL
    }
}
