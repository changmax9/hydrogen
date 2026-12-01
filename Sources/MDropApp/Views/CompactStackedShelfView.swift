import AppKit
import MDropCore
import SwiftUI

struct CompactStackedShelfView: View {
    @Bindable var store: ShelfStore
    let onDock: () -> Void
    let onQuickLook: () -> Void
    let onAddClipboard: () -> Void
    let onRevealInFinder: ([URL]) -> Void
    let onAction: (BuiltinActionID) -> Void
    let onChange: () -> Void
    let onClose: () -> Void

    private enum ItemCollectionKind: Equatable {
        case folders
        case documents
        case mixed
    }

    @AppStorage(AppPreferences.reduceMotionKey)
    private var reduceShelfMotion = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @State private var isHovering = false
    @State private var isDraggingItems = false
    @State private var collectionKind: ItemCollectionKind = .mixed

    var body: some View {
        ZStack {
            HStack {
                closeButton
                Spacer()
                menuButton
            }
            .frame(maxHeight: .infinity, alignment: .top)
            .padding(
                ShelfMotionProfile.reference.controlCenterInset
                    - ShelfMotionProfile.reference.controlDiameter / 2
                    - 5
            )
            .opacity(topChromeOpacity)
            .animation(chromeHoverAnimation, value: isShelfHovered)

            thumbnailStack

            titlePill
                .frame(maxHeight: .infinity, alignment: .bottom)
                .padding(.horizontal, 8)
                .padding(.bottom, 10)
                .opacity(isDraggingItems ? 0.20 : 1)
        }
        .padding(5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(
            .rect(cornerRadius: ShelfChromeStyle.cornerRadius(for: .compact))
        )
        .contextMenu {
            ShelfMenuContent(
                store: store,
                onDock: onDock,
                onQuickLook: onQuickLook,
                onAddClipboard: onAddClipboard,
                onRevealInFinder: onRevealInFinder,
                onAction: onAction,
                onChange: onChange
            )
        }
        .onHover { hovering in
            withAnimation(hoverAnimation) {
                isHovering = hovering
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(
            AppLocalization.format(
                "%lld items, %@",
                Int64(store.shelf.items.count),
                store.shelf.items.last?.displayName ?? ""
            )
        )
        .animation(stackAnimation, value: store.shelf.items)
        .animation(dragChromeAnimation, value: isDraggingItems)
        .onDisappear {
            isDraggingItems = false
        }
        .task(id: store.shelf.items) {
            collectionKind = await Self.classifyCollectionKind(
                for: store.shelf.items
            )
        }
    }

    private var isShelfHovered: Bool {
        isHovering || store.isPointerInsideShelf
    }

    private var topChromeOpacity: Double {
        if isDraggingItems { return 0.18 }
        return isShelfHovered || store.isCustomizationPresented ? 1.0 : 0.80
    }

    private var closeButton: some View {
        Button(action: onClose) {
            ShelfCircleControlLabel(systemName: "xmark", role: .close)
        }
        .buttonStyle(ShelfControlButtonStyle())
        .help("Close Shelf")
        .accessibilityLabel("Close Shelf")
    }

    private var menuButton: some View {
        Menu {
            ShelfMenuContent(
                store: store,
                onDock: onDock,
                onQuickLook: onQuickLook,
                onAddClipboard: onAddClipboard,
                onRevealInFinder: onRevealInFinder,
                onAction: onAction,
                onChange: onChange
            )
        } label: {
            ShelfCircleControlLabel(
                systemName: "chevron.down"
            )
        }
        .menuStyle(.button)
        .buttonStyle(ShelfControlButtonStyle())
        .menuIndicator(.hidden)
        .fixedSize()
        .frame(
            width: ShelfMotionProfile.reference.controlDiameter,
            height: ShelfMotionProfile.reference.controlDiameter
        )
        .contentShape(.circle)
        .help(AppLocalization.string("Shelf Actions"))
        .accessibilityLabel(AppLocalization.string("Shelf Actions"))
        .popover(
            isPresented: $store.isCustomizationPresented,
            attachmentAnchor: .rect(.bounds),
            arrowEdge: .top
        ) {
            ShelfCustomizationView(store: store, onChange: onChange)
        }
    }

    private var thumbnailStack: some View {
        let visibleItems = Array(store.shelf.items.suffix(3))
        let transforms = CompactShelfLayout.transforms(
            itemCount: store.shelf.items.count,
            reduceMotion: reduceMotion
        )
        let dragItems = ShelfDragSelection.items(
            from: store.shelf.items,
            selectedItemIDs: store.selectedItemIDs,
            initiatingItemID: store.shelf.items.last?.id,
            dragsEntireShelf: true
        )
        let fansOnHover = isShelfHovered && !isDraggingItems && !reduceMotion

        return ZStack {
            ZStack {
                ForEach(Array(visibleItems.enumerated()), id: \.element.id) { index, item in
                    let transform = transforms[index]
                    let isFrontCard = index == visibleItems.count - 1
                    let cardOffsetX: CGFloat = fansOnHover
                        ? CGFloat(transform.x) * 1.42
                        : CGFloat(transform.x)
                    let cardOffsetY: CGFloat = fansOnHover
                        ? CGFloat(transform.y) + (isFrontCard ? -3.5 : -1.5)
                        : CGFloat(transform.y)
                    let cardRotation: Double = fansOnHover
                        ? transform.rotationDegrees + (transform.rotationDegrees == 0 ? 0 : (transform.rotationDegrees < 0 ? -3.0 : 3.0))
                        : transform.rotationDegrees
                    let cardScale: CGFloat = fansOnHover
                        ? CGFloat(transform.scale) * (isFrontCard ? 1.035 : 1.01)
                        : CGFloat(transform.scale)

                    thumbnailCard(item, isFrontCard: isFrontCard)
                        .offset(x: cardOffsetX, y: cardOffsetY)
                        .rotationEffect(.degrees(cardRotation))
                        .scaleEffect(cardScale)
                        .transition(cardTransition)
                        .zIndex(Double(index))
                }
            }
            .scaleEffect(isDraggingItems && !reduceMotion ? 0.90 : 1)
            .opacity(isDraggingItems ? 0 : 1)
            .animation(hoverAnimation, value: isShelfHovered)

            if store.shelf.items.count > 1, !isDraggingItems {
                itemCountBadge
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 2)
                    .padding(.bottom, 5)
                    .zIndex(8)
                    .allowsHitTesting(false)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .opacity.combined(with: .scale(scale: 0.78))
                    )
            }

            ShelfItemsDragSourceView(
                items: dragItems,
                onDraggingChanged: { isDraggingItems = $0 },
                onDragCompleted: handleDragCompletion,
                onDoubleClick: onQuickLook
            )
            .frame(width: 92, height: 104)
            .zIndex(10)
        }
        .frame(width: 92, height: 104)
        .offset(y: -8)
    }

    private var itemCountBadge: some View {
        Text(verbatim: "\(store.shelf.items.count)")
            .font(.system(size: 10.5, weight: .bold, design: .rounded))
            .monospacedDigit()
            .contentTransition(.numericText())
            .foregroundStyle(colorScheme == .dark ? Color.black.opacity(0.90) : Color.white)
            .padding(.horizontal, 6.5)
            .frame(minWidth: 20, minHeight: 19)
            .background {
                Capsule(style: .continuous)
                    .fill(accent)
                    .overlay {
                        Capsule(style: .continuous)
                            .strokeBorder(
                                Color.white.opacity(colorScheme == .dark ? 0.34 : 0.55),
                                lineWidth: 0.75
                            )
                    }
            }
            .shadow(color: .black.opacity(0.14), radius: 4, y: 1.5)
            .scaleEffect(isShelfHovered && !reduceMotion ? 1.06 : 1)
            .animation(hoverAnimation, value: isShelfHovered)
            .animation(stackAnimation, value: store.shelf.items.count)
    }

    private func handleDragCompletion(
        _ completion: ShelfItemsDragCompletion
    ) {
        let action = ShelfItemsDragBehavior.completionAction(
            shelfItemIDs: store.shelf.items.map(\.id),
            completion: completion
        )
        switch action {
        case .none:
            break
        case let .remove(itemIDs):
            store.remove(itemIDs)
            onChange()
        case let .close(itemIDs):
            store.remove(itemIDs)
            onClose()
        }
    }

    private func thumbnailCard(_ item: ShelfItemRecord, isFrontCard: Bool) -> some View {
        ShelfThumbnailView(
            item: item,
            size: CGSize(width: 70, height: 90)
        )
        .opacity(isFrontCard ? 1 : 0.94)
        .shadow(
            color: .black.opacity(
                isShelfHovered
                    ? ShelfChromeStyle.cardHoverShadowOpacity
                    : ShelfChromeStyle.cardRestingShadowOpacity
            ),
            radius: isShelfHovered
                ? ShelfChromeStyle.cardHoverShadowRadius
                : ShelfChromeStyle.cardRestingShadowRadius,
            y: isShelfHovered
                ? ShelfChromeStyle.cardHoverShadowY
                : ShelfChromeStyle.cardRestingShadowY
        )
    }

    private var titlePill: some View {
        let currentLabel = label
        let isPreviewingAction = store.instantActionPreviewTitle != nil
        let showsLeadingGlyph = isPreviewingAction || store.shelf.isPinned

        let titleInk: Color = colorScheme == .dark
            ? Color.white.opacity(0.92)
            : Color.black.opacity(0.88)

        return HStack(spacing: 5) {
            if isPreviewingAction {
                Image(systemName: "bolt.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(accent)
                    .transition(.opacity.combined(with: .scale(scale: 0.75)))
            } else if store.shelf.isPinned {
                Image(systemName: "pin.fill")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(accent)
                    .transition(.opacity.combined(with: .scale(scale: 0.75)))
            }

            ShelfMarqueeText(
                text: currentLabel,
                isHovering: isShelfHovered,
                viewportWidth: showsLeadingGlyph ? 96 : 112,
                viewportHeight: 18
            )
            .foregroundStyle(isPreviewingAction ? accent : titleInk)
        }
        .padding(.horizontal, 11)
        .frame(width: 136, height: 28)
        .background {
            ZStack {
                Color.clear
                    .modifier(
                        ShelfGlassSurface(
                            shape: Capsule(),
                            interactive: false,
                            rimIntensity: isPreviewingAction ? 1.0 : 0.78,
                            rimTint: isPreviewingAction ? accent : nil
                        )
                    )
                if isPreviewingAction {
                    Capsule(style: .continuous)
                        .fill(accent.opacity(colorScheme == .dark ? 0.16 : 0.11))
                }
            }
        }
        .animation(
            reduceMotion ? .easeOut(duration: 0.1) : .spring(duration: 0.22, bounce: 0.12),
            value: isPreviewingAction
        )
        .animation(
            reduceMotion ? .easeOut(duration: 0.1) : .spring(duration: 0.22, bounce: 0.12),
            value: store.shelf.isPinned
        )
        .allowsHitTesting(false)
        .accessibilityLabel(currentLabel)
    }

    private var label: String {
        if let preview = store.instantActionPreviewTitle {
            return preview
        }
        if !store.shelf.name.isEmpty {
            return store.shelf.name
        }
        guard store.shelf.items.count > 1 else {
            return store.shelf.items.first?.displayName
                ?? AppLocalization.string("Shelf")
        }

        switch collectionKind {
        case .folders:
            return AppLocalization.format(
                "%lld Folders",
                Int64(store.shelf.items.count)
            )
        case .documents:
            return AppLocalization.format(
                "%lld Documents",
                Int64(store.shelf.items.count)
            )
        case .mixed:
            return AppLocalization.format(
                "%lld Items",
                Int64(store.shelf.items.count)
            )
        }
    }

    private nonisolated static func classifyCollectionKind(
        for items: [ShelfItemRecord]
    ) async -> ItemCollectionKind {
        guard items.count > 1 else { return .mixed }
        let urls = items.compactMap(\.fileURL)
        guard urls.count == items.count else { return .mixed }
        return await Task.detached(priority: .utility) {
            var allDirectories = true
            var allFiles = true
            for url in urls {
                let isDir = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
                if isDir {
                    allFiles = false
                } else {
                    allDirectories = false
                }
                if !allDirectories && !allFiles {
                    return ItemCollectionKind.mixed
                }
            }
            if allDirectories { return .folders }
            if allFiles { return .documents }
            return .mixed
        }.value
    }

    private var reduceMotion: Bool {
        reduceShelfMotion
            || systemReduceMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var stackAnimation: Animation {
        reduceMotion
            ? .linear(duration: 0.12)
            : .spring(
                duration: ShelfMotionProfile.reference.stackDuration,
                bounce: 0.22
            )
    }

    private var dragChromeAnimation: Animation {
        reduceMotion
            ? .linear(duration: 0.08)
            : .spring(duration: 0.24, bounce: 0.12)
    }

    private var cardTransition: AnyTransition {
        reduceMotion
            ? .opacity
            : .opacity.combined(
                with: .scale(
                    scale: 0.90,
                    anchor: .bottom
                )
            )
    }

    private var hoverAnimation: Animation {
        reduceMotion
            ? .linear(duration: 0.08)
            : .spring(duration: 0.30, bounce: 0.22)
    }

    private var chromeHoverAnimation: Animation {
        reduceMotion
            ? .linear(duration: 0.08)
            : .easeOut(duration: ShelfMotionProfile.reference.hoverChromeDuration)
    }
}
