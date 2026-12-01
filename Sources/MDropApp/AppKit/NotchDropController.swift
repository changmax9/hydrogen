import AppKit
import MDropCore
import Observation
import QuartzCore
import SwiftUI

@MainActor
private final class NotchDropContainerView: DropReceiverNSView {
    override var isOpaque: Bool { false }

    func configureCapsuleMask(cornerRadius: CGFloat) {
        wantsLayer = true
        guard let layer else { return }
        layer.backgroundColor = NSColor.clear.cgColor
        layer.isOpaque = false
        layer.masksToBounds = true
        layer.cornerCurve = .continuous
        layer.cornerRadius = cornerRadius
    }
}

@MainActor
final class NotchDropController {
    private let onDrop: ([DropRepresentation], CGPoint) -> Void
    private var panel: NSPanel?
    private var dropContainer: NotchDropContainerView?
    private let state = NotchDropState()
    private var pendingImports = 0
    private var hideTask: Task<Void, Never>?
    private var idleHideDeadline: ContinuousClock.Instant?

    private let panelSize = NSSize(width: 224, height: 46)

    init(onDrop: @escaping ([DropRepresentation], CGPoint) -> Void) {
        self.onDrop = onDrop
    }

    func update(pointer: CGPoint) {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(pointer) }) else {
            hide()
            return
        }
        let topInset = Self.topClearance(for: screen)
        let triggerHeight = topInset + 84
        let target = NSRect(
            x: screen.frame.midX - 170,
            y: screen.frame.maxY - triggerHeight,
            width: 340,
            height: triggerHeight
        )
        guard target.contains(pointer) else {
            hide()
            return
        }

        let panel = ensurePanel()
        syncAppearance(of: panel)
        let origin = NSPoint(
            x: screen.frame.midX - panel.frame.width / 2,
            y: screen.frame.maxY - topInset - panel.frame.height - 8
        )
        if panel.frame.origin != origin {
            panel.setFrameOrigin(origin)
        }
        if !panel.isVisible {
            let reduceMotion = AppPreferences.reduceMotion()
                || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            if reduceMotion {
                panel.alphaValue = 1
                panel.orderFrontRegardless()
            } else {
                panel.alphaValue = 0
                panel.orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.16
                    context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
                    panel.animator().alphaValue = 1
                }
            }
        }
        bumpIdleHideDeadline()
    }

    private static func topClearance(for screen: NSScreen) -> CGFloat {
        let menuBarHeight = max(0, screen.frame.maxY - screen.visibleFrame.maxY)
        let notchHeight = max(0, screen.safeAreaInsets.top)
        return max(notchHeight, menuBarHeight)
    }

    private func ensurePanel() -> NSPanel {
        if let panel {
            return panel
        }
        let created = NSPanel(
            contentRect: NSRect(origin: .zero, size: panelSize),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )

        let container = NotchDropContainerView(frame: NSRect(origin: .zero, size: panelSize))
        container.configureCapsuleMask(cornerRadius: panelSize.height / 2)

        let hostingView = NSHostingView(rootView: NotchDropView(state: state))
        hostingView.frame = container.bounds
        hostingView.autoresizingMask = [.width, .height]
        hostingView.wantsLayer = true
        hostingView.layer?.backgroundColor = NSColor.clear.cgColor
        hostingView.layer?.isOpaque = false
        container.addSubview(hostingView)

        let onDropHandler = onDrop
        container.onTargeted = { [weak self] targeted in
            self?.state.isTargeted = targeted
        }
        container.onImportingChanged = { [weak self] importing in
            guard let self else { return }
            pendingImports += importing ? 1 : -1
            state.isImporting = pendingImports > 0
            if pendingImports == 0 { hide() }
        }
        container.onDrop = { [weak self] representations, point in
            onDropHandler(representations, point)
            self?.state.isTargeted = false
            self?.hide()
        }

        created.contentView = container
        created.backgroundColor = .clear
        created.isOpaque = false
        created.hasShadow = false
        created.level = .statusBar
        created.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        created.hidesOnDeactivate = false
        created.animationBehavior = .none
        syncAppearance(of: created)

        dropContainer = container
        panel = created
        return created
    }

    private func syncAppearance(of panel: NSPanel) {
        let target: NSAppearance? = switch AppPreferences.appearanceMode() {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
        if panel.appearance?.name != target?.name {
            panel.appearance = target
        }
    }

    private func bumpIdleHideDeadline() {
        idleHideDeadline = ContinuousClock.now + .seconds(1.2)
        guard hideTask == nil else { return }
        hideTask = Task { [weak self] in
            while let self, let deadline = self.idleHideDeadline {
                let remaining = deadline - ContinuousClock.now
                if remaining > .zero {
                    try? await Task.sleep(for: remaining)
                    guard !Task.isCancelled else { return }
                    continue
                }
                if let panel = self.panel,
                   NSEvent.pressedMouseButtons & 1 != 0,
                   panel.frame.insetBy(dx: -24, dy: -24).contains(NSEvent.mouseLocation) {
                    // Pausing over the target must never make it disappear under the file.
                    self.idleHideDeadline = ContinuousClock.now + .seconds(1.2)
                    continue
                }
                self.hideTask = nil
                self.hide()
                return
            }
        }
    }

    func hide() {
        guard pendingImports == 0 else { return }
        idleHideDeadline = nil
        hideTask?.cancel()
        hideTask = nil
        state.isTargeted = false
        if panel?.isVisible == true {
            panel?.orderOut(nil)
        }
    }
}

@MainActor
@Observable
private final class NotchDropState {
    var isTargeted = false
    var isImporting = false
}

private struct NotchDropView: View {
    @Bindable var state: NotchDropState
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.glassBlurStrengthKey) private var glassBlurStrength = AppPreferences.defaultGlassBlurStrength
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false
    @AppStorage(AppPreferences.appearanceModeKey)
    private var appearanceModeRaw = HydrogenAppearance.system.rawValue
    @AppStorage(AppPreferences.accentColorKey)
    private var accentColorRaw = HydrogenAccent.hydrogen.rawValue
    @State private var languageController = AppLanguageController.shared

    private var appearanceMode: HydrogenAppearance {
        HydrogenAppearance(rawValue: appearanceModeRaw) ?? .system
    }

    private var resolvedColorScheme: ColorScheme {
        appearanceMode.preferredColorScheme ?? systemColorScheme
    }

    private var accent: Color {
        (HydrogenAccent(rawValue: accentColorRaw) ?? .hydrogen)
            .color(for: resolvedColorScheme)
    }

    private var reduceMotion: Bool {
        systemReduceMotion
            || reduceShelfMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var body: some View {
        let shape = Capsule(style: .continuous)

        HStack(spacing: 10) {
            ZStack {
                Circle()
                    .fill(
                        accent.opacity(
                            state.isTargeted
                                ? (resolvedColorScheme == .dark ? 0.28 : 0.18)
                                : (resolvedColorScheme == .dark ? 0.16 : 0.11)
                        )
                    )
                    .frame(width: 28, height: 28)

                if state.isImporting {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: state.isTargeted ? "tray.and.arrow.down.fill" : "square.stack.3d.up.fill")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(accent)
                        .contentTransition(reduceMotion ? .identity : .symbolEffect(.replace))
                }
            }
            .scaleEffect(state.isTargeted && !reduceMotion ? 1.10 : 1)

            Text(
                state.isImporting
                    ? AppLocalization.string("Adding items…")
                    : AppLocalization.string(state.isTargeted ? "Release to add" : "Drop to Hydrogen")
            )
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .lineLimit(1)
        }
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background {
            HydrogenGlassBackdrop(shape: shape, strength: AppPreferences.normalizedGlassBlurStrength(glassBlurStrength))
            if state.isTargeted {
                shape.fill(accent.opacity(resolvedColorScheme == .dark ? 0.14 : 0.08))
            }
        }
        .clipShape(shape)
        .overlay {
            ShelfSpecularRim(shape: shape, intensity: state.isTargeted ? 1.15 : 0.90)
        }
        .animation(
            reduceMotion ? .easeOut(duration: 0.10) : .spring(duration: 0.24, bounce: 0.20),
            value: state.isTargeted
        )
        .tint(accent)
        .preferredColorScheme(appearanceMode.preferredColorScheme)
        .environment(\.hydrogenAccent, accent)
        .environment(\.hydrogenReduceMotion, reduceMotion)
        .environment(languageController)
        .environment(\.locale, languageController.locale)
    }
}
