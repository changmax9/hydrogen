import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private var shownForAnnouncement = false
    private nonisolated(unsafe) var defaultsObserver: NSObjectProtocol?

    init(
        languageController: AppLanguageController = .shared
    ) {
        let rootView = SettingsView()
            .environment(languageController)
            .environment(
                \.locale,
                languageController.locale
            )
        let hostingController = NSHostingController(
            rootView: rootView
        )
        let contentSize = NSSize(
            width: SettingsLayout.preferredWidth,
            height: SettingsLayout.preferredHeight
        )
        let window = NSWindow(
            contentRect: NSRect(
                origin: .zero,
                size: contentSize
            ),
            styleMask: [
                .titled,
                .closable,
                .miniaturizable,
                .resizable,
                .fullSizeContentView
            ],
            backing: .buffered,
            defer: false
        )
        hostingController.view.wantsLayer = true
        hostingController.view.layer?.backgroundColor = NSColor.clear.cgColor
        window.backgroundColor = .clear
        window.isOpaque = false
        window.contentViewController = hostingController
        window.setContentSize(contentSize)
        window.contentMinSize = NSSize(
            width: SettingsLayout.minimumWidth,
            height: SettingsLayout.minimumHeight
        )
        window.isReleasedWhenClosed = false
        window.tabbingMode = .disallowed
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.titlebarSeparatorStyle = .none
        window.toolbarStyle = .unified
        window.setFrameAutosaveName("Hydrogen.Settings.Glass")

        super.init(window: window)
        window.delegate = self
        refreshLanguage()
        syncAppearance()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.syncAppearance()
            }
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is unavailable")
    }

    deinit {
        if let defaultsObserver {
            NotificationCenter.default.removeObserver(defaultsObserver)
        }
    }

    func showIncomingAnnouncement() {
        guard let window, !window.isVisible else { return }
        shownForAnnouncement = true
        window.center()
        window.orderFrontRegardless()
    }

    func announcementDidEnd() {
        if shownForAnnouncement {
            shownForAnnouncement = false
            window?.orderOut(nil)
        }
    }

    func windowWillClose(_ notification: Notification) {
        shownForAnnouncement = false
        AnnouncementStore.shared.dismissActiveAnnouncement()
    }

    func show() {
        shownForAnnouncement = false
        guard let window else { return }
        refreshLanguage()
        syncAppearance()
        if !window.isVisible {
            window.center()
        }
        showWindow(nil)
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func refreshLanguage() {
        window?.title = AppLocalization.string("Settings")
    }

    private func syncAppearance() {
        guard let window else { return }
        let target: NSAppearance? = switch AppPreferences.appearanceMode() {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        if window.appearance?.name != target?.name {
            window.appearance = target
        }
    }
}
