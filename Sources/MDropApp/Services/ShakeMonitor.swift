import AppKit
import MDropCore

@MainActor
final class ShakeMonitor {
    private static let supportedDragTypes: Set<NSPasteboard.PasteboardType> = Set(
        [
            NSPasteboard.PasteboardType.fileURL,
            .URL,
            .string,
            .png,
            .tiff
        ] +
        NSFilePromiseReceiver.readableDraggedTypes.map {
            NSPasteboard.PasteboardType(rawValue: $0)
        }
    )

    private var detector = ShakeDetector()
    private var shakeEnabled = true
    private var notchDropEnabled = true
    private var detectorSensitivity = 0.5
    private var isStarted = false
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var defaultsObserver: NSObjectProtocol?
    private var hasTriggeredDuringDrag = false
    private var baselineDragChangeCount = NSPasteboard(name: .drag).changeCount
    private var lastCheckedDragChangeCount = Int.min
    private var lastDragHadSupportedPayload = false
    private let onShake: (CGPoint) -> Void
    private let onDrag: ((CGPoint) -> Void)?
    private let onDragEnded: (() -> Void)?

    init(
        onDrag: ((CGPoint) -> Void)? = nil,
        onDragEnded: (() -> Void)? = nil,
        onShake: @escaping (CGPoint) -> Void
    ) {
        self.onDrag = onDrag
        self.onDragEnded = onDragEnded
        self.onShake = onShake
        refreshPreferences()
    }

    static func shouldMonitorDrags(
        shakeEnabled: Bool,
        notchDropEnabled: Bool
    ) -> Bool {
        shakeEnabled || notchDropEnabled
    }

    func start() {
        guard !isStarted else { return }
        isStarted = true
        baselineDragChangeCount = NSPasteboard(name: .drag).changeCount
        lastCheckedDragChangeCount = baselineDragChangeCount
        lastDragHadSupportedPayload = false
        refreshPreferences()
        defaultsObserver = NotificationCenter.default.addObserver(
            forName: UserDefaults.didChangeNotification,
            object: UserDefaults.standard,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshPreferences()
            }
        }
        reconcileEventMonitors()
    }

    private func refreshPreferences() {
        let nextShake = AppPreferences.shakeEnabled()
        let nextNotch = AppPreferences.notchDropEnabled()
        let nextSensitivity = AppPreferences.shakeSensitivity()

        let monitorPolicyChanged =
            Self.shouldMonitorDrags(shakeEnabled: shakeEnabled, notchDropEnabled: notchDropEnabled)
            != Self.shouldMonitorDrags(shakeEnabled: nextShake, notchDropEnabled: nextNotch)

        shakeEnabled = nextShake
        notchDropEnabled = nextNotch

        if nextSensitivity != detectorSensitivity {
            detectorSensitivity = nextSensitivity
            detector = Self.makeDetector(sensitivity: nextSensitivity)
        }

        if isStarted && monitorPolicyChanged {
            reconcileEventMonitors()
        }
    }

    private func reconcileEventMonitors() {
        if Self.shouldMonitorDrags(shakeEnabled: shakeEnabled, notchDropEnabled: notchDropEnabled) {
            installMonitorsIfNeeded()
        } else {
            removeMonitors()
            detector.reset()
            hasTriggeredDuringDrag = false
            onDragEnded?()
        }
    }

    private func installMonitorsIfNeeded() {
        guard globalMonitor == nil && localMonitor == nil else { return }
        let events: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) {
            [weak self] event in
            let eventType = event.type
            let timestamp = event.timestamp
            Task { @MainActor [weak self] in
                self?.handle(eventType: eventType, timestamp: timestamp)
            }
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) {
            [weak self] event in
            self?.handle(eventType: event.type, timestamp: event.timestamp)
            return event
        }
    }

    private func removeMonitors() {
        if let globalMonitor {
            NSEvent.removeMonitor(globalMonitor)
            self.globalMonitor = nil
        }
        if let localMonitor {
            NSEvent.removeMonitor(localMonitor)
            self.localMonitor = nil
        }
    }

    private func handle(eventType: NSEvent.EventType, timestamp: TimeInterval) {
        if eventType == .leftMouseDown {
            detector.reset()
            hasTriggeredDuringDrag = false
            baselineDragChangeCount = NSPasteboard(name: .drag).changeCount
            lastCheckedDragChangeCount = baselineDragChangeCount
            lastDragHadSupportedPayload = false
            return
        }
        if eventType == .leftMouseUp {
            detector.reset()
            hasTriggeredDuringDrag = false
            baselineDragChangeCount = NSPasteboard(name: .drag).changeCount
            lastCheckedDragChangeCount = baselineDragChangeCount
            lastDragHadSupportedPayload = false
            onDragEnded?()
            return
        }

        guard hasSupportedDragPayload() else {
            detector.reset()
            return
        }
        let point = NSEvent.mouseLocation
        if notchDropEnabled {
            onDrag?(point)
        }
        guard shakeEnabled, !hasTriggeredDuringDrag else { return }
        if detector.record(x: point.x, at: timestamp) {
            hasTriggeredDuringDrag = true
            onShake(point)
        }
    }

    private static func makeDetector(sensitivity: Double) -> ShakeDetector {
        ShakeDetector(
            configuration: .init(
                minimumSegmentDistance: 30 - sensitivity * 18
            )
        )
    }

    private func hasSupportedDragPayload() -> Bool {
        let pasteboard = NSPasteboard(name: .drag)
        let changeCount = pasteboard.changeCount
        // Ordinary window/shelf drags never touch the drag pasteboard, even when it
        // still retains stale types from an earlier file drag.
        guard changeCount != baselineDragChangeCount else {
            return false
        }
        if changeCount == lastCheckedDragChangeCount {
            return lastDragHadSupportedPayload
        }
        lastCheckedDragChangeCount = changeCount
        let types = pasteboard.types ?? []
        let supported = types.contains(where: Self.supportedDragTypes.contains)
        lastDragHadSupportedPayload = supported
        return supported
    }

    func stop() {
        isStarted = false
        removeMonitors()
        if let defaultsObserver {
            NotificationCenter.default.removeObserver(defaultsObserver)
            self.defaultsObserver = nil
        }
    }
}
