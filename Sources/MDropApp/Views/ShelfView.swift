import AppKit
import MDropCore
import SwiftUI

struct ShelfView: View {
    @Bindable var store: ShelfStore
    let onLayoutFadeOutCompleted: (UUID) -> Void
    let onLayoutTargetMounted: (UUID) -> Void
    let onLayoutFadeInCompleted: (UUID) -> Void
    let onDock: () -> Void
    let onQuickLook: () -> Void
    let onAddClipboard: () -> Void
    let onRevealInFinder: ([URL]) -> Void
    let onAction: (BuiltinActionID) -> Void
    let onChange: () -> Void
    let onClose: () -> Void
    @Namespace private var glassNamespace
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.colorSchemeContrast) private var colorSchemeContrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey)
    private var reduceShelfMotion = false
    @AppStorage(AppPreferences.appearanceModeKey)
    private var appearanceModeRaw = HydrogenAppearance.system.rawValue
    @AppStorage(AppPreferences.accentColorKey)
    private var accentColorRaw = HydrogenAccent.hydrogen.rawValue
    @State private var languageController =
        AppLanguageController.shared
    @State private var hasStartedEntrance = false
    @State private var surfaceScaleX: CGFloat = 0.94
    @State private var surfaceScaleY: CGFloat = 0.94
    @State private var surfaceOffsetY: CGFloat = 5
    @State private var surfaceOpacity: CGFloat = 0
    @State private var entranceContentOpacity: CGFloat = 1
    @State private var entranceContentScale: CGFloat = 1
    @State private var layoutContentOpacity: CGFloat = 1
    @State private var layoutAnimationGeneration = UUID()

    private var appearanceMode: HydrogenAppearance {
        HydrogenAppearance(rawValue: appearanceModeRaw) ?? .system
    }

    private var accentChoice: HydrogenAccent {
        HydrogenAccent(rawValue: accentColorRaw) ?? .hydrogen
    }

    private var resolvedColorScheme: ColorScheme {
        appearanceMode.preferredColorScheme ?? systemColorScheme
    }

    private var accent: Color {
        accentChoice.color(for: resolvedColorScheme)
    }

    var body: some View {
        GlassEffectContainer(spacing: 10) {
            ZStack {
                shelfContent
                    .id(store.shelf.presentationState)
                    .frame(
                        width: transitionContentSize?.width,
                        height: transitionContentSize?.height
                    )
                    .opacity(resolvedContentOpacity * (store.isReceivingDrop || store.isImporting ? 0.14 : 1))
                    .animation(reduceMotion ? .easeOut(duration: 0.1) : .smooth(duration: 0.18), value: store.isReceivingDrop)
                    .animation(.easeOut(duration: 0.15), value: store.isImporting)
                    .scaleEffect(resolvedContentScale)
                    .allowsHitTesting(!store.isLayoutTransitioning && !store.isReceivingDrop && !store.isImporting)
                    .task(id: store.shelf.presentationState) {
                        // The surrounding host survives .id changes. Re-run for every
                        // mounted layout instead of waiting for the recovery timer.
                        await Task.yield()
                        guard !Task.isCancelled else { return }
                        notifyLayoutTargetMountedIfNeeded()
                    }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .contentShape(
                .rect(cornerRadius: animatedCornerRadius)
            )
            .background {
                if reduceTransparency {
                    RoundedRectangle(cornerRadius: animatedCornerRadius, style: .continuous)
                        .fill(Color(nsColor: .windowBackgroundColor))
                }
            }
            .glassEffect(
                .regular,
                in: .rect(cornerRadius: animatedCornerRadius)
            )
            .clipShape(
                RoundedRectangle(
                    cornerRadius: animatedCornerRadius,
                    style: .continuous
                )
            )
            .glassEffectID(
                store.shelf.id,
                in: glassNamespace
            )
            .animation(
                surfaceMorphAnimation,
                value: surfacePresentationState
            )
            .scaleEffect(
                x: resolvedSurfaceScaleX,
                y: resolvedSurfaceScaleY
            )
            .offset(y: resolvedSurfaceOffsetY)
            .opacity(resolvedSurfaceOpacity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(store.isClosing ? 0 : 1)
        .task {
            await runEntrance()
        }
        .onAppear {
            layoutContentOpacity =
                store.isLayoutContentVisible ? 1 : 0
        }
        .onChange(of: store.isLayoutContentVisible) { _, isVisible in
            animateLayoutContent(isVisible: isVisible)
        }
        .animation(
            reduceMotion
                ? .linear(duration: 0.01)
                : .easeOut(
                    duration: ShelfMotionProfile.reference.closeDuration
                ),
            value: store.isClosing
        )
        .animation(
            reduceMotion
                ? .linear(duration: 0.01)
                : .spring(duration: 0.22, bounce: 0.0),
            value: store.isReceivingDrop
        )
        .animation(
            reduceMotion
                ? .linear(duration: 0.01)
                : .spring(duration: 0.20, bounce: 0.0),
            value: store.isDraggingWindow
        )
        .overlay {
            ZStack {
                let shape = RoundedRectangle(
                    cornerRadius: animatedCornerRadius,
                    style: .continuous
                )
                shape
                    .stroke(
                        .primary.opacity(
                            ShelfChromeStyle.outerStrokeOpacity
                        ),
                        lineWidth: ShelfChromeStyle.outerStrokeWidth
                    )

                ShelfSpecularRim(
                    shape: shape,
                    intensity: store.isDraggingWindow ? 1.25 : 0.85
                )
            }
            .scaleEffect(
                x: resolvedSurfaceScaleX,
                y: resolvedSurfaceScaleY
            )
            .offset(y: resolvedSurfaceOffsetY)
            .opacity(resolvedSurfaceOpacity)
            .allowsHitTesting(false)
        }
        .overlay {
            if colorSchemeContrast == .increased {
                RoundedRectangle(
                    cornerRadius: animatedCornerRadius,
                    style: .continuous
                )
                .stroke(.white.opacity(0.46), lineWidth: 1.25)
                .scaleEffect(
                    x: resolvedSurfaceScaleX,
                    y: resolvedSurfaceScaleY
                )
                .offset(y: resolvedSurfaceOffsetY)
                .opacity(resolvedSurfaceOpacity)
                .allowsHitTesting(false)
            }
        }
        .overlay {
            ShelfDropFeedbackView(store: store, cornerRadius: animatedCornerRadius)
                .allowsHitTesting(false)
        }
        .task(id: store.dropReceipt?.id) {
            guard let receipt = store.dropReceipt else { return }
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            store.clearDropReceipt(id: receipt.id)
        }
        .alert(
            "Hydrogen",
            isPresented: Binding(
                get: { store.errorMessage != nil },
                set: { if !$0 { store.errorMessage = nil } }
            )
        ) {
            Button("OK") { store.errorMessage = nil }
        } message: {
            Text(store.errorMessage ?? "")
        }
        .overlay {
            ZStack {
                if store.isCommandBarPresented {
                    CommandBarView(
                        store: store,
                        onAction: onAction
                    )
                    .transition(commandBarTransition)
                    .padding(10)
                }
            }
            .animation(
                overlayAnimation,
                value: store.isCommandBarPresented
            )
        }
        .overlay(alignment: .bottom) {
            ZStack(alignment: .bottom) {
                if let progress = store.actionProgress {
                    HStack(spacing: 10) {
                        ProgressView(value: progress)
                            .tint(accent)
                            .frame(width: 150)
                        if let cancel = store.cancelAction {
                            Button("Cancel", action: cancel)
                                .buttonStyle(.glass)
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .modifier(ShelfGlassSurface(shape: Capsule(), interactive: false, rimTint: accent))
                    .padding(.bottom, 16)
                    .accessibilityLabel("Action progress")
                    .transition(progressHUDTransition)
                }
            }
            .animation(
                overlayAnimation,
                value: store.actionProgress != nil
            )
        }
        .tint(accent)
        .preferredColorScheme(appearanceMode.preferredColorScheme)
        .environment(\.hydrogenAccent, accent)
        .environment(\.hydrogenReduceMotion, reduceMotion)
        .environment(languageController)
        .environment(\.locale, languageController.locale)
    }

    @ViewBuilder
    private var shelfContent: some View {
        switch store.shelf.presentationState {
        case .empty:
            EmptyShelfView(
                store: store,
                isReceivingDrop: store.isReceivingDrop,
                onClose: onClose
            )
            .transition(
                .opacity.combined(with: .scale(scale: 0.96))
            )
        case .docked:
            DockedShelfView(
                store: store,
                onUndock: onDock,
                onClose: onClose
            )
        case .compact, .instantActions, .detail:
            CompactStackedShelfView(
                store: store,
                onDock: onDock,
                onQuickLook: onQuickLook,
                onAddClipboard: onAddClipboard,
                onRevealInFinder: onRevealInFinder,
                onAction: onAction,
                onChange: onChange,
                onClose: onClose
            )
            .transition(
                .opacity.combined(with: .scale(scale: 0.96))
            )
        }
    }

    private var reduceMotion: Bool {
        reduceShelfMotion
            || systemReduceMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var interactiveSurfaceScale: CGFloat {
        guard !reduceMotion else { return 1 }
        if store.isClosing { return 0.93 }
        if store.isDraggingWindow { return 0.992 }
        return 1
    }

    private var resolvedSurfaceScaleX: CGFloat {
        let entrance = store.animatesInitialAppearance && !reduceMotion
            ? surfaceScaleX
            : 1
        return entrance * interactiveSurfaceScale
    }

    private var resolvedSurfaceScaleY: CGFloat {
        let entrance = store.animatesInitialAppearance && !reduceMotion
            ? surfaceScaleY
            : 1
        return entrance * interactiveSurfaceScale
    }

    private var resolvedSurfaceOffsetY: CGFloat {
        guard store.animatesInitialAppearance && !reduceMotion else { return 0 }
        return surfaceOffsetY
    }

    private var resolvedSurfaceOpacity: CGFloat {
        store.animatesInitialAppearance ? surfaceOpacity : 1
    }

    private var resolvedContentOpacity: CGFloat {
        let entranceOpacity = store.animatesInitialAppearance
            ? entranceContentOpacity
            : 1
        return entranceOpacity * layoutContentOpacity
    }

    private var resolvedContentScale: CGFloat {
        let entranceScale = store.animatesInitialAppearance
            ? entranceContentScale
            : 1
        return entranceScale
    }

    private var animatedCornerRadius: CGFloat {
        glassCornerRadius
    }

    private var surfacePresentationState: ShelfPresentationState {
        store.pendingPresentationState
            ?? store.shelf.presentationState
    }

    private var transitionContentSize: CGSize? {
        guard store.isLayoutTransitioning else { return nil }
        if store.shelf.presentationState
            == store.pendingPresentationState
        {
            return store.layoutTargetSize
        }
        return store.layoutSourceSize
    }

    private var layoutVisibilityAnimation: Animation {
        return reduceMotion
            ? .linear(
                duration: store.layoutContentFadeDuration
            )
            : .easeInOut(
                duration: store.layoutContentFadeDuration
            )
    }

    private var surfaceMorphAnimation: Animation {
        let duration = ShelfChromeStyle.surfaceMorphDuration(reduceMotion: reduceMotion)
        return reduceMotion ? .linear(duration: duration) : .easeInOut(duration: duration)
    }

    private var overlayAnimation: Animation {
        reduceMotion
            ? .linear(duration: 0.10)
            : .spring(duration: 0.24, bounce: 0.14)
    }

    @MainActor
    private func animateLayoutContent(isVisible: Bool) {
        guard let transitionID = store.layoutTransitionID else {
            layoutContentOpacity = isVisible ? 1 : 0
            return
        }

        let generation = UUID()
        layoutAnimationGeneration = generation

        withAnimation(
            layoutVisibilityAnimation,
            completionCriteria: .logicallyComplete
        ) {
            layoutContentOpacity = isVisible ? 1 : 0
        } completion: {
            guard layoutAnimationGeneration == generation else { return }
            if isVisible {
                onLayoutFadeInCompleted(transitionID)
            } else {
                onLayoutFadeOutCompleted(transitionID)
            }
        }
    }

    @MainActor
    private func notifyLayoutTargetMountedIfNeeded() {
        guard store.isLayoutTransitioning,
              !store.isLayoutContentVisible,
              store.shelf.presentationState
                == store.pendingPresentationState,
              let transitionID = store.layoutTransitionID
        else { return }
        onLayoutTargetMounted(transitionID)
    }

    private var commandBarTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .scale(scale: 0.94)
                .combined(with: .opacity)
    }

    private var progressHUDTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .move(edge: .bottom)
                .combined(with: .opacity)
    }

    @MainActor
    private func runEntrance() async {
        guard !hasStartedEntrance else { return }
        hasStartedEntrance = true

        guard store.animatesInitialAppearance else {
            surfaceScaleX = 1
            surfaceScaleY = 1
            surfaceOffsetY = 0
            surfaceOpacity = 1
            entranceContentOpacity = 1
            entranceContentScale = 1
            return
        }

        await Task.yield()
        if reduceMotion {
            withAnimation(
                .linear(
                    duration:
                        ShelfMotionProfile.reference.reducedMotionDuration
                )
            ) {
                surfaceOpacity = 1
                entranceContentOpacity = 1
            }
            surfaceScaleX = 1
            surfaceScaleY = 1
            surfaceOffsetY = 0
            entranceContentScale = 1
            return
        }

        withAnimation(
            .spring(
                duration: ShelfMotionProfile.reference.appearanceDuration,
                bounce: 0.0
            )
        ) {
            surfaceScaleX = 1
            surfaceScaleY = 1
            surfaceOffsetY = 0
            surfaceOpacity = 1
            entranceContentOpacity = 1
            entranceContentScale = 1
        }
    }

    private var glassCornerRadius: CGFloat {
        ShelfChromeStyle.cornerRadius(for: surfacePresentationState)
    }
}

private struct EmptyShelfView: View {
    @Bindable var store: ShelfStore
    let isReceivingDrop: Bool
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion

    var body: some View {
        let isHovered = showsChrome

        ZStack {
            VStack(spacing: 11) {
                ZStack {
                    Circle()
                        .fill(
                            accent.opacity(
                                isHovered
                                    ? (colorScheme == .dark ? 0.20 : 0.13)
                                    : (colorScheme == .dark ? 0.13 : 0.08)
                            )
                        )
                        .frame(width: 44, height: 44)

                    Image(systemName: "tray.and.arrow.down")
                        .font(.system(size: 18, weight: .semibold))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(accent)
                }
                .scaleEffect(isHovered && !reduceMotion ? 1.06 : 1)
                .offset(y: isHovered && !reduceMotion ? -2.5 : 0)

                Text(
                    store.instantActionPreviewTitle
                        ?? AppLocalization.string("Drop files here")
                )
                .font(
                    .system(
                        size: 13.5,
                        weight: .semibold,
                        design: .rounded
                    )
                )
                .foregroundStyle(.primary.opacity(isHovered ? 0.88 : 0.68))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 18)
            }
            .allowsHitTesting(false)
            .animation(
                reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.28, bounce: 0.20),
                value: isHovered
            )

            emptyChrome
                .opacity(showsChrome ? 1 : 0)
                .scaleEffect(showsChrome || reduceMotion ? 1 : 0.84, anchor: .topLeading)
                .allowsHitTesting(showsChrome)
                .accessibilityHidden(!showsChrome)
                .animation(
                    reduceMotion
                        ? .easeOut(duration: ShelfMotionProfile.reference.hoverChromeDuration)
                        : .spring(duration: 0.22, bounce: 0.12),
                    value: showsChrome
                )
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(
            .rect(
                cornerRadius:
                    ShelfMotionProfile.reference.emptyCornerRadius
            )
        )
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Empty Hydrogen Shelf")
    }

    private var emptyChrome: some View {
        ZStack {
            VStack {
                HStack {
                    Button(action: onClose) {
                        ShelfCircleControlLabel(systemName: "xmark", role: .close)
                    }
                    .buttonStyle(ShelfControlButtonStyle())
                    .help("Close Shelf")
                    .accessibilityLabel("Close Shelf")

                    Spacer()
                }
                Spacer()
            }
            .padding(
                ShelfMotionProfile.reference.controlCenterInset
                    - ShelfMotionProfile.reference.controlDiameter / 2
            )
        }
    }

    private var showsChrome: Bool {
        store.isPointerInsideShelf && !isReceivingDrop
    }
}

enum ShelfControlRole {
    case standard
    case close
    case accent
}

struct ShelfCircleControlLabel: View {
    let systemName: String
    var role: ShelfControlRole = .standard
    var iconRotationDegrees: Double = 0
    var externallyHovered: Bool? = nil
    @State private var internalHovered = false
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false

    private var isHovered: Bool {
        externallyHovered ?? internalHovered
    }

    private var reduceMotion: Bool {
        systemReduceMotion
            || reduceShelfMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var iconStyle: Color {
        switch role {
        case .standard:
            .primary.opacity(isHovered ? 0.96 : 0.78)
        case .close:
            isHovered ? .primary : .primary.opacity(0.76)
        case .accent:
            isHovered ? accent : .primary.opacity(0.84)
        }
    }

    var body: some View {
        Image(systemName: systemName)
            .font(.system(size: ShelfMotionProfile.reference.controlIconPointSize, weight: .semibold))
            .foregroundStyle(iconStyle)
            .rotationEffect(.degrees(iconRotationDegrees))
            .offset(y: systemName == "chevron.down" && iconRotationDegrees == 0 && isHovered && !reduceMotion ? 0.75 : 0)
            .animation(
                reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.78),
                value: iconRotationDegrees
            )
            .frame(
                width: ShelfMotionProfile.reference.controlDiameter,
                height: ShelfMotionProfile.reference.controlDiameter
            )
            .modifier(
                ShelfGlassSurface(
                    shape: Circle(),
                    interactive: true,
                    rimIntensity: isHovered ? 1.15 : 0.85,
                    rimTint: role == .accent && isHovered ? accent : nil
                )
            )
            .contentShape(.circle)
            .scaleEffect(externallyHovered == true && !reduceMotion ? 1.055 : 1)
            .offset(y: externallyHovered == true && !reduceMotion ? -1.0 : 0)
            .brightness(externallyHovered == true ? 0.04 : 0)
            .animation(
                reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.74),
                value: isHovered
            )
            .onHover { hovering in
                if externallyHovered == nil {
                    internalHovered = hovering
                }
            }
    }
}

private struct CommandBarView: View {
    @Bindable var store: ShelfStore
    let onAction: (BuiltinActionID) -> Void
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.hydrogenAccent) private var accent

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

        VStack(spacing: 0) {
            HStack(spacing: 7) {
                Image(systemName: "command")
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(accent)

                CommandBarSearchField(
                    text: $store.commandQuery,
                    focusRequestID: store.commandBarFocusRequestID,
                    canRequestFocus: { store.isCommandBarPresented }
                )
                .frame(height: 20)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)

            Divider()
                .opacity(0.14)

            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(filteredActions, id: \.rawValue) { action in
                        CommandBarActionRow(action: action) {
                            onAction(action)
                        }
                    }
                }
                .padding(6)
            }
            .scrollIndicators(.hidden)
            .frame(maxHeight: 220)
        }
        .frame(maxWidth: 330)
        .background {
            if reduceTransparency {
                shape.fill(Color(nsColor: .windowBackgroundColor))
            }
        }
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .clipShape(shape)
        .overlay {
            ShelfSpecularRim(shape: shape, intensity: 0.95)
        }
        .shadow(
            color: .black.opacity(
                ShelfChromeStyle.commandBarShadowOpacity
            ),
            radius: ShelfChromeStyle.commandBarShadowRadius,
            y: ShelfChromeStyle.commandBarShadowY
        )
    }

    private var filteredActions: [BuiltinActionID] {
        let available = BuiltinActionCatalog.availableActions(for: store.shelf.items)
        return BuiltinActionID.allCases.filter {
            available.contains($0) &&
            (store.commandQuery.isEmpty ||
             $0.displayTitle.localizedCaseInsensitiveContains(store.commandQuery))
        }
    }
}

private struct CommandBarActionRow: View {
    let action: BuiltinActionID
    let onSelect: () -> Void
    @State private var isHovering = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                ZStack {
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(
                            isHovering
                                ? accent.opacity(colorScheme == .dark ? 0.24 : 0.16)
                                : Color.primary.opacity(colorScheme == .dark ? 0.07 : 0.05)
                        )
                        .frame(width: 24, height: 24)
                    Image(systemName: action.symbolName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(isHovering ? accent : .primary.opacity(0.80))
                }

                Text(action.displayTitle)
                    .font(.system(size: 12.5, weight: isHovering ? .semibold : .medium, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)

                Spacer(minLength: 8)

                Image(systemName: "arrow.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accent)
                    .opacity(isHovering ? 0.9 : 0)
                    .offset(x: isHovering || reduceMotion ? 0 : -4)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background {
                let rowShape = RoundedRectangle(cornerRadius: 11, style: .continuous)
                rowShape
                    .fill(
                        isHovering
                            ? accent.opacity(colorScheme == .dark ? 0.16 : 0.11)
                            : .clear
                    )
                    .overlay {
                        if isHovering {
                            rowShape.strokeBorder(accent.opacity(0.32), lineWidth: 0.75)
                        }
                    }
            }
            .contentShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
        }
        .buttonStyle(ShelfControlButtonStyle(hoverScale: 1.012, pressedScale: 0.982, hoverLift: 0))
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .spring(response: 0.22, dampingFraction: 0.78)) {
                isHovering = hovering
            }
        }
    }
}

private struct DockedShelfView: View {
    @Bindable var store: ShelfStore
    let onUndock: () -> Void
    let onClose: () -> Void
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent

    var body: some View {
        let dragItems = ShelfDragSelection.items(
            from: store.shelf.items,
            selectedItemIDs: store.selectedItemIDs,
            initiatingItemID: store.shelf.items.first?.id,
            dragsEntireShelf: true
        )
        let overflowCount = max(0, store.shelf.items.count - 3)

        VStack(spacing: 8) {
            Button(action: onUndock) {
                ShelfCircleControlLabel(
                    systemName: store.shelf.dockedEdge == .left ? "chevron.right" : "chevron.left",
                    role: .accent
                )
            }
            .buttonStyle(ShelfControlButtonStyle())
            .help("Dock to Edge")
            .accessibilityLabel("Dock to Edge")

            VStack(spacing: 6) {
                ForEach(Array(store.shelf.items.prefix(3))) { item in
                    DockedShelfItemSlot(item: item, dragItems: dragItems)
                }

                if overflowCount > 0 {
                    Text(verbatim: "+\(overflowCount)")
                        .font(.system(size: 10.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2.5)
                        .background {
                            Capsule(style: .continuous)
                                .fill(accent.opacity(colorScheme == .dark ? 0.18 : 0.12))
                                .overlay {
                                    Capsule(style: .continuous)
                                        .strokeBorder(accent.opacity(0.32), lineWidth: 0.65)
                                }
                        }
                }
            }

            Spacer(minLength: 0)

            Button(action: onClose) {
                ShelfCircleControlLabel(systemName: "xmark", role: .close)
            }
            .buttonStyle(ShelfControlButtonStyle())
            .help("Close Shelf")
            .accessibilityLabel("Close Shelf")
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private struct DockedShelfItemSlot: View {
    let item: ShelfItemRecord
    let dragItems: [ShelfItemRecord]
    @State private var isHovering = false
    @Environment(\.hydrogenReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            ShelfThumbnailView(
                item: item,
                size: CGSize(width: 42, height: 42),
                cornerRadius: 7
            )
            .shadow(
                color: .black.opacity(
                    isHovering
                        ? ShelfChromeStyle.cardHoverShadowOpacity
                        : ShelfChromeStyle.itemIconShadowOpacity
                ),
                radius: isHovering ? 5 : ShelfChromeStyle.itemIconShadowRadius,
                y: isHovering ? 2.5 : ShelfChromeStyle.itemIconShadowY
            )
            .scaleEffect(isHovering && !reduceMotion ? 1.07 : 1)
            .offset(y: isHovering && !reduceMotion ? -1 : 0)

            ShelfItemsDragSourceView(
                items: dragItems,
                onDraggingChanged: { _ in }
            )
            .frame(width: 44, height: 44)
        }
        .frame(width: 44, height: 44)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.74)) {
                isHovering = hovering
            }
        }
    }
}
