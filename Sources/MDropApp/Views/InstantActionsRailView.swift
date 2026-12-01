import AppKit
import MDropCore
import SwiftUI

struct InstantActionSlot: Identifiable, Equatable {
    let index: Int
    let action: BuiltinActionID
    let isAvailable: Bool

    var id: Int { index }
}

enum InstantActionsRailPolicy {
    static func slots(
        for items: [ShelfItemRecord],
        selectedItemIDs: Set<UUID>,
        configuredActions: [BuiltinActionID]
    ) -> [InstantActionSlot] {
        guard !items.isEmpty else { return [] }
        let selectedItems = selectedItemIDs.isEmpty
            ? items
            : items.filter { selectedItemIDs.contains($0.id) }
        let available = BuiltinActionCatalog.availableActions(for: selectedItems)
        return configuredActions
            .prefix(ShelfInstantActionLayout.actionLimit)
            .enumerated()
            .map { index, action in
                InstantActionSlot(
                    index: index,
                    action: action,
                    isAvailable: available.contains(action)
                )
            }
    }
}

struct InstantActionsRailView: View {
    @Bindable var store: ShelfStore
    let onAction: (BuiltinActionID) -> Void
    var onGlassLayout: (Int, Bool, Bool, Bool) -> Void = { _, _, _, _ in }

    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false
    @AppStorage(AppPreferences.appearanceModeKey)
    private var appearanceModeRaw = HydrogenAppearance.system.rawValue
    @AppStorage(AppPreferences.accentColorKey)
    private var accentColorRaw = HydrogenAccent.hydrogen.rawValue
    @AppStorage(AppPreferences.instantActionSlot1Key)
    private var slot1 = AppPreferences.defaultInstantActionIDs[0].rawValue
    @AppStorage(AppPreferences.instantActionSlot2Key)
    private var slot2 = AppPreferences.defaultInstantActionIDs[1].rawValue
    @AppStorage(AppPreferences.instantActionSlot3Key)
    private var slot3 = AppPreferences.defaultInstantActionIDs[2].rawValue
    @AppStorage(AppPreferences.instantActionSlot4Key)
    private var slot4 = AppPreferences.defaultInstantActionIDs[3].rawValue
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var languageController = AppLanguageController.shared
    @State private var hoveredSlotIndex: Int?
    @State private var isEntryHovered = false
    @State private var collapseTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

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

    var body: some View {
        let panelWidth = CGFloat(ShelfInstantActionLayout.panel.width)
        let panelHeight = CGFloat(ShelfInstantActionLayout.panel.height)
        let railHeight = CGFloat(ShelfInstantActionLayout.entryHitDiameter)

        ZStack(alignment: .bottom) {
            // Keep a minimal non-zero 8-bit alpha hit bridge while expanded so moving
            // across gaps between the 4 orbs never falls through to the window behind.
            if isExpanded {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.01))
                    .frame(width: panelWidth, height: panelHeight)
            }

            ZStack {
                ForEach(slots) { slot in
                    actionButton(slot)
                        .position(
                            x: panelWidth / 2 + offset(for: slot),
                            y: railHeight / 2
                        )
                }
            }
            .frame(width: panelWidth, height: railHeight)

            // Glyphs stay outside the glass compositor in this transparent child panel.
            ZStack {
                ForEach(slots) { slot in
                    let isSlotHovered = isExpanded && hoveredSlotIndex == slot.index
                    Image(systemName: slot.action.symbolName)
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(
                            isSlotHovered && slot.isAvailable ? accent : iconColor
                        )
                        .scaleEffect(
                            isExpanded
                                ? (isSlotHovered && !reduceMotion ? 1.12 : 1.0)
                                : (reduceMotion ? 1.0 : 0.58)
                        )
                        .opacity(isExpanded ? (slot.isAvailable ? 1 : 0.34) : 0)
                        .offset(
                            x: offset(for: slot),
                            y: isSlotHovered && !reduceMotion ? -1.0 : 0
                        )
                }

                Image(systemName: "bolt.fill")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .scaleEffect(
                        isExpanded
                            ? (reduceMotion ? 1.0 : 0.45)
                            : (isEntryHovered && !reduceMotion ? 1.10 : 1.0)
                    )
                    .rotationEffect(.degrees(isExpanded && !reduceMotion ? -22 : 0))
                    .opacity(isExpanded || slots.isEmpty ? 0 : 1)
            }
            .frame(width: panelWidth, height: railHeight)
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            if !isExpanded && !slots.isEmpty {
                // Generous full-height hit zone spanning the top gap and collapsed orb,
                // using non-zero 8-bit alpha so macOS WindowServer always delivers hover events.
                Button(action: expand) {
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.01))
                        .frame(width: 84, height: panelHeight)
                        .contentShape(Capsule(style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    isEntryHovered = hovering
                    if hovering { expand() }
                }
                .help("Instant Actions")
                .accessibilityLabel("Show Instant Actions")
            }
        }
        .frame(
            width: panelWidth,
            height: panelHeight,
            alignment: .bottom
        )
        .animation(railAnimation, value: isExpanded)
        .animation(hoverSpring, value: hoveredSlotIndex)
        .animation(hoverSpring, value: isEntryHovered)
        .contentShape(.rect)
        .onHover { hovering in
            collapseTask?.cancel()
            collapseTask = nil
            guard !hovering else { return }
            collapseTask = Task { @MainActor in
                do {
                    try await Task.sleep(for: .milliseconds(220))
                } catch { return }
                guard !Task.isCancelled else { return }
                hoveredSlotIndex = nil
                store.dismissInstantActions()
            }
        }
        .onAppear { syncGlassLayout() }
        .onChange(of: isExpanded) { _, _ in syncGlassLayout() }
        .onChange(of: reduceTransparency) { _, _ in syncGlassLayout() }
        .onChange(of: reduceMotion) { _, _ in syncGlassLayout() }
        .onChange(of: slots) { _, newSlots in
            if newSlots.isEmpty { store.dismissInstantActions() }
            syncGlassLayout()
        }
        .onExitCommand { store.dismissInstantActions() }
        .onDisappear {
            collapseTask?.cancel()
            collapseTask = nil
            hoveredSlotIndex = nil
            isEntryHovered = false
            store.instantActionPreviewTitle = nil
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Instant Actions")
        .tint(accent)
        .preferredColorScheme(appearanceMode.preferredColorScheme)
        .environment(\.hydrogenAccent, accent)
        .environment(\.hydrogenReduceMotion, reduceMotion)
        .environment(languageController)
        .environment(\.locale, languageController.locale)
    }

    private func actionButton(_ slot: InstantActionSlot) -> some View {
        let isHovered = isExpanded ? hoveredSlotIndex == slot.index : isEntryHovered
        let diameter = CGFloat(
            isExpanded
                ? ShelfInstantActionLayout.actionDiameter
                : ShelfInstantActionLayout.entryVisibleDiameter
        )
        let hitDiameter = CGFloat(ShelfInstantActionLayout.entryHitDiameter)

        return Button {
            guard isExpanded, slot.isAvailable else { return }
            hoveredSlotIndex = nil
            store.dismissInstantActions()
            Task { @MainActor in
                await Task.yield()
                onAction(slot.action)
            }
        } label: {
            ZStack {
                // Non-zero 8-bit alpha hit layer prevents macOS WindowServer hover fall-through
                // across the interior of the transparent glass circle.
                Circle()
                    .fill(Color.white.opacity(0.01))
                    .frame(width: hitDiameter, height: hitDiameter)

                Circle()
                    .fill(
                        isHovered && slot.isAvailable && !reduceTransparency
                            ? accent.opacity(resolvedColorScheme == .dark ? 0.14 : 0.08)
                            : .clear
                    )
                    .frame(width: diameter, height: diameter)
                    .background {
                        if reduceTransparency {
                            Circle().fill(Color(nsColor: .windowBackgroundColor))
                                .overlay { Circle().stroke(.primary.opacity(0.35), lineWidth: 1) }
                        }
                    }
                    .overlay {
                        if !reduceTransparency {
                            let restingStrokeOpacity = colorSchemeContrast == .increased
                                ? 0.35
                                : (resolvedColorScheme == .dark
                                    ? ShelfChromeStyle.controlOutlineOpacityDark
                                    : ShelfChromeStyle.controlOutlineOpacityLight)
                            Circle()
                                .strokeBorder(
                                    isHovered && slot.isAvailable
                                        ? accent.opacity(resolvedColorScheme == .dark ? 0.42 : 0.34)
                                        : Color.primary.opacity(restingStrokeOpacity),
                                    lineWidth: isHovered && slot.isAvailable
                                        ? 0.9
                                        : (colorSchemeContrast == .increased ? 1.0 : 0.5)
                                )
                                .shadow(
                                    color: .black.opacity(resolvedColorScheme == .dark ? 0.10 : 0.05),
                                    radius: 2,
                                    y: 0.75
                                )
                                .overlay {
                                    Circle().strokeBorder(
                                        LinearGradient(
                                            colors: [
                                                .white.opacity(resolvedColorScheme == .dark ? 0.42 : 0.90),
                                                .clear,
                                                .white.opacity(resolvedColorScheme == .dark ? 0.16 : 0.35)
                                            ],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        ),
                                        lineWidth: 0.75
                                    )
                                }
                        }
                    }
            }
            .frame(width: hitDiameter, height: hitDiameter)
            .contentShape(.circle)
        }
        .buttonStyle(ShelfControlButtonStyle(hoverScale: 1.045, pressedScale: 0.90, hoverLift: -1.0))
        .opacity(isExpanded ? (slot.isAvailable ? 1 : 0.34) : (slot.index == 0 ? 1 : 0))
        .disabled(isExpanded && !slot.isAvailable)
        .allowsHitTesting(isExpanded)
        .accessibilityHidden(!isExpanded)
        .onHover { hovering in
            guard isExpanded else { return }
            if hovering {
                hoveredSlotIndex = slot.index
                store.instantActionPreviewTitle = slot.action.displayTitle
            } else if hoveredSlotIndex == slot.index {
                hoveredSlotIndex = nil
                store.instantActionPreviewTitle = nil
            }
        }
        .help(slot.isAvailable ? slot.action.displayTitle : AppLocalization.string("Not available for these items"))
        .accessibilityLabel(slot.action.displayTitle)
    }

    private func syncGlassLayout() {
        onGlassLayout(slots.count, isExpanded, reduceMotion, reduceTransparency)
    }

    private func expand() {
        guard !slots.isEmpty else { return }
        collapseTask?.cancel()
        collapseTask = nil
        store.isInstantActionsPresented = true
    }

    private func offset(for slot: InstantActionSlot) -> CGFloat {
        CGFloat(ShelfInstantActionLayout.horizontalOffset(
            index: slot.index,
            buttonCount: slots.count,
            isExpanded: isExpanded
        ))
    }

    private var slots: [InstantActionSlot] {
        InstantActionsRailPolicy.slots(
            for: store.shelf.items,
            selectedItemIDs: store.selectedItemIDs,
            configuredActions: AppPreferences.instantActionIDs(rawValues: [slot1, slot2, slot3, slot4])
        )
    }

    private var isExpanded: Bool { store.isInstantActionsPresented && !slots.isEmpty }
    private var iconColor: Color {
        resolvedColorScheme == .dark ? .white.opacity(0.78) : .black.opacity(0.58)
    }
    private var reduceMotion: Bool {
        reduceShelfMotion || systemReduceMotion || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }
    private var railAnimation: Animation? {
        reduceMotion ? nil : .spring(duration: 0.28, bounce: 0.18)
    }
    private var hoverSpring: Animation? {
        reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.74)
    }
}

final class InstantActionGlassView: NSGlassEffectContainerView {
    private let surfaceContainer = NSView()
    private var surfaces: [NSGlassEffectView] = []
    private var expanded = false
    private var itemCount = 0
    private var lastLayoutSize = NSSize.zero

    override init(frame: NSRect) {
        super.init(frame: frame)
        clipsToBounds = false
        surfaceContainer.clipsToBounds = false
        spacing = ShelfInstantActionLayout.actionSpacing
        surfaceContainer.frame = bounds
        surfaceContainer.autoresizingMask = [.width, .height]
        contentView = surfaceContainer
        for _ in 0..<ShelfInstantActionLayout.actionLimit {
            let surface = NSGlassEffectView()
            surface.style = .clear
            // These controls have no shelf glass behind them. A light adaptive
            // tint matches the controls on the shelf without stacking blur layers.
            surface.tintColor = NSColor(name: nil) { appearance in
                appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                    ? NSColor.white.withAlphaComponent(0.06)
                    : NSColor.white.withAlphaComponent(0.36)
            }
            // SwiftUI already supplies hover/press feedback; AppKit's interactive
            // material would darken the hovered circle a second time.
            if #available(macOS 27, *) { surface.effectIsInteractive = false }
            surfaceContainer.addSubview(surface)
            surfaces.append(surface)
        }
    }

    required init?(coder: NSCoder) { nil }
    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    func update(count: Int, expanded: Bool, reduceMotion: Bool) {
        guard itemCount != count || self.expanded != expanded else { return }
        let shouldAnimate = itemCount > 0 && self.expanded != expanded && !reduceMotion
        itemCount = count
        self.expanded = expanded
        positionSurfaces(animated: shouldAnimate)
    }

    override func layout() {
        super.layout()
        if lastLayoutSize != bounds.size {
            lastLayoutSize = bounds.size
            positionSurfaces(animated: false)
        }
    }

    private func positionSurfaces(animated: Bool) {
        let diameter = expanded
            ? ShelfInstantActionLayout.actionDiameter
            : ShelfInstantActionLayout.entryVisibleDiameter
        NSAnimationContext.runAnimationGroup { context in
            context.duration = animated ? ShelfInstantActionLayout.animationDuration : 0
            context.timingFunction = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
            for (index, surface) in surfaces.enumerated() {
                let offset = ShelfInstantActionLayout.horizontalOffset(
                    index: index, buttonCount: itemCount, isExpanded: expanded
                )
                let frame = NSRect(
                    x: bounds.midX + offset - diameter / 2,
                    y: bounds.midY - diameter / 2,
                    width: diameter, height: diameter
                )
                surface.cornerRadius = diameter / 2
                let opacity: CGFloat = index < itemCount && (expanded || index == 0) ? 1 : 0
                if animated {
                    surface.animator().frame = frame
                    surface.animator().alphaValue = opacity
                } else {
                    surface.frame = frame
                    surface.alphaValue = opacity
                }
            }
        }
    }
}
