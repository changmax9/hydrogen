import AppKit
import MDropCore
import SwiftUI

struct ShelfSharingMenuSections<Service> {
    let primary: [Service]
    let overflow: [Service]
}

enum ShelfSharingMenuPolicy {
    static let primaryLimit = 4

    static func sections<Service>(
        for services: [Service],
        primaryLimit: Int = primaryLimit
    ) -> ShelfSharingMenuSections<Service> {
        let splitIndex = min(max(primaryLimit, 0), services.count)
        return ShelfSharingMenuSections(
            primary: Array(services[..<splitIndex]),
            overflow: Array(services[splitIndex...])
        )
    }
}

enum ShelfActionMenuPolicy {
    private static let promotedActions: Set<BuiltinActionID> = [
        .systemShare,
        .copyTo,
        .moveTo
    ]
    private static let textActionOrder: [BuiltinActionID] = [
        .copyText
    ]
    private static let imageActionOrder: [BuiltinActionID] = [
        .resizeImages,
        .convertImages,
        .compressImages,
        .removeImageMetadata,
        .stitchImages,
        .extractText,
        .createPDF
    ]
    private static let generalActionOrder: [BuiltinActionID] = [
        .rename,
        .createArchive,
        .copyPath,
        .moveToTrash
    ]

    struct Sections {
        let text: [BuiltinActionID]
        let image: [BuiltinActionID]
        let general: [BuiltinActionID]

        var isEmpty: Bool {
            text.isEmpty && image.isEmpty && general.isEmpty
        }
    }

    static func sections(
        from availableActions: Set<BuiltinActionID>
    ) -> Sections {
        let remaining = BuiltinActionID.allCases.filter {
            availableActions.contains($0)
                && !promotedActions.contains($0)
                && !textActionOrder.contains($0)
                && !imageActionOrder.contains($0)
                && !generalActionOrder.contains($0)
        }
        return Sections(
            text: textActionOrder.filter(availableActions.contains),
            image: imageActionOrder.filter(availableActions.contains),
            general:
                generalActionOrder.filter(availableActions.contains)
                + remaining
        )
    }

    static func submenuActions(
        from availableActions: Set<BuiltinActionID>
    ) -> [BuiltinActionID] {
        let sections = sections(from: availableActions)
        return sections.text + sections.image + sections.general
    }
}

@MainActor
private enum ShelfMenuHelpers {
    static func selectedItems(in store: ShelfStore) -> [ShelfItemRecord] {
        guard !store.selectedItemIDs.isEmpty else {
            return store.shelf.items
        }
        return store.shelf.items.filter {
            store.selectedItemIDs.contains($0.id)
        }
    }

    static func sharingItems(for items: [ShelfItemRecord]) -> [Any] {
        items.map {
            switch $0.payload {
            case let .file(reference):
                reference.resolvedURL() as NSURL
            case let .text(value):
                value as NSString
            case let .url(url):
                url as NSURL
            }
        }
    }

    static func sharingServices(for items: [Any]) -> [NSSharingService] {
        let selector = NSSelectorFromString("sharingServicesForItems:")
        return (NSSharingService.self as AnyObject)
            .perform(selector, with: items)?
            .takeUnretainedValue() as? [NSSharingService] ?? []
    }

    static func openWithApplications(for fileURLs: [URL]) -> [URL] {
        guard let first = fileURLs.first else { return [] }
        let defaultApplication = NSWorkspace.shared
            .urlForApplication(toOpen: first)?
            .standardizedFileURL
        return NSWorkspace.shared.urlsForApplications(toOpen: first)
            .sorted { lhs, rhs in
                let normalizedLHS = lhs.standardizedFileURL
                let normalizedRHS = rhs.standardizedFileURL
                if normalizedLHS == defaultApplication {
                    return normalizedRHS != defaultApplication
                }
                if normalizedRHS == defaultApplication {
                    return false
                }
                return applicationName(lhs)
                    .localizedCaseInsensitiveCompare(applicationName(rhs))
                    == .orderedAscending
            }
    }

    static func copyTitle(for items: [ShelfItemRecord]) -> String {
        guard items.count == 1, let item = items.first else {
            return AppLocalization.format(
                "Copy %lld Items",
                Int64(items.count)
            )
        }
        return AppLocalization.format(
            "Copy “%@”",
            truncatedTitle(item.displayName, limit: 22)
        )
    }

    static func truncatedTitle(_ raw: String, limit: Int) -> String {
        let singleLine = raw
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "\r", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard singleLine.count > limit, limit > 5 else {
            return singleLine
        }
        let leadingCount = (limit - 1) / 2
        let trailingCount = limit - 1 - leadingCount
        return "\(singleLine.prefix(leadingCount))…\(singleLine.suffix(trailingCount))"
    }

    static func applicationName(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    static func applicationIcon(_ url: URL) -> NSImage {
        NSWorkspace.shared.icon(forFile: url.path)
    }

    static func open(_ fileURLs: [URL], with applicationURL: URL) {
        guard !fileURLs.isEmpty else { return }
        NSWorkspace.shared.open(
            fileURLs,
            withApplicationAt: applicationURL,
            configuration: .init()
        ) { _, _ in }
    }
}

/// Native context-menu content (used by right-click and keyboard action-menu shortcut).
struct ShelfMenuContent: View {
    @Bindable var store: ShelfStore
    let onDock: () -> Void
    let onQuickLook: () -> Void
    let onAddClipboard: () -> Void
    let onRevealInFinder: ([URL]) -> Void
    let onAction: (BuiltinActionID) -> Void
    let onChange: () -> Void

    var body: some View {
        let items = ShelfMenuHelpers.selectedItems(in: store)
        let urls = items.compactMap(\.fileURL)
        let applications = ShelfMenuHelpers.openWithApplications(for: urls)
        let sharingPayload = ShelfMenuHelpers.sharingItems(for: items)
        let services = ShelfMenuHelpers.sharingServices(for: sharingPayload)
        let sharingSections = ShelfSharingMenuPolicy.sections(for: services)
        let actions = BuiltinActionCatalog.availableActions(for: items)
        let actionSections = ShelfActionMenuPolicy.sections(from: actions)

        Group {
            if !applications.isEmpty {
                Menu {
                    ForEach(applications, id: \.self) { applicationURL in
                        Button {
                            ShelfMenuHelpers.open(urls, with: applicationURL)
                        } label: {
                            Label {
                                Text(ShelfMenuHelpers.applicationName(applicationURL))
                            } icon: {
                                Image(nsImage: ShelfMenuHelpers.applicationIcon(applicationURL))
                                    .resizable().scaledToFit().frame(width: 16, height: 16)
                            }
                        }
                    }
                } label: {
                    Label {
                        Text(AppLocalization.string("Open With"))
                    } icon: {
                        Image(nsImage: ShelfMenuHelpers.applicationIcon(applications[0]))
                            .resizable().scaledToFit().frame(width: 16, height: 16)
                    }
                }
            }

            Button(AppLocalization.string("Show in Finder"), systemImage: "finder") {
                onRevealInFinder(urls)
            }
            .disabled(urls.isEmpty)

            Button(AppLocalization.string("Quick Look"), systemImage: "eye", action: onQuickLook)
                .disabled(urls.isEmpty)

            if !services.isEmpty {
                Divider()
                ForEach(
                    Array(sharingSections.primary.enumerated()),
                    id: \.offset
                ) { _, service in
                    sharingServiceButton(service, sharingItems: sharingPayload)
                }
                if !sharingSections.overflow.isEmpty {
                    Menu(AppLocalization.string("More"), systemImage: "ellipsis") {
                        ForEach(
                            Array(sharingSections.overflow.enumerated()),
                            id: \.offset
                        ) { _, service in
                            sharingServiceButton(service, sharingItems: sharingPayload)
                        }
                    }
                }
            }

            Divider()

            Button(
                AppLocalization.string("Add From Clipboard"),
                systemImage: "square.and.arrow.down",
                action: onAddClipboard
            )
            Button(
                ShelfMenuHelpers.copyTitle(for: items),
                systemImage: "document.on.document"
            ) {
                ShelfPasteboardWriter.write(items, to: .general)
            }

            if actions.contains(.copyTo) {
                Button(
                    AppLocalization.string("Copy to…"),
                    systemImage: BuiltinActionID.copyTo.symbolName
                ) {
                    onAction(.copyTo)
                }
            }
            if actions.contains(.moveTo) {
                Button(
                    AppLocalization.string("Move to…"),
                    systemImage: BuiltinActionID.moveTo.symbolName
                ) {
                    onAction(.moveTo)
                }
            }

            if !actionSections.isEmpty {
                Menu(AppLocalization.string("All Actions"), systemImage: "ellipsis.circle") {
                    if !actionSections.text.isEmpty {
                        Section(AppLocalization.string("Text Actions")) {
                            actionButtons(actionSections.text)
                        }
                    }
                    if !actionSections.image.isEmpty {
                        Section(AppLocalization.string("Image Actions")) {
                            actionButtons(actionSections.image)
                        }
                    }
                    if !actionSections.general.isEmpty {
                        Section(AppLocalization.string("General Actions")) {
                            actionButtons(actionSections.general)
                        }
                    }
                }
            }

            Divider()

            Button(AppLocalization.string("Clear Shelf"), systemImage: "xmark.bin") {
                store.remove(Set(store.shelf.items.map(\.id)))
                onChange()
            }
            Button(
                AppLocalization.string("Dock to Edge"),
                systemImage: "dock.rectangle",
                action: onDock
            )
            Button(AppLocalization.string("Customize"), systemImage: "paintbrush.pointed.fill") {
                store.isCustomizationPresented = true
            }

            Divider()

            Button(AppLocalization.string("Settings…"), systemImage: "gearshape") {
                AppServices.openSettings?()
            }
        }
    }

    private func sharingServiceButton(
        _ service: NSSharingService,
        sharingItems: [Any]
    ) -> some View {
        Button {
            service.perform(withItems: sharingItems)
        } label: {
            Label {
                Text(service.title)
            } icon: {
                Image(nsImage: service.image)
                    .resizable().scaledToFit().frame(width: 16, height: 16)
            }
        }
    }

    @ViewBuilder
    private func actionButtons(
        _ actions: [BuiltinActionID]
    ) -> some View {
        ForEach(actions, id: \.rawValue) { action in
            Button(
                action.displayTitle,
                systemImage: action.symbolName
            ) {
                onAction(action)
            }
        }
    }
}

/// Custom Nexora-inspired Liquid Glass dropdown popover for Shelf actions.
struct ShelfActionsPopoverView: View {
    private enum Page: Equatable {
        case root
        case openWith
        case moreSharing
        case allActions
    }

    @Bindable var store: ShelfStore
    let onDock: () -> Void
    let onQuickLook: () -> Void
    let onAddClipboard: () -> Void
    let onRevealInFinder: ([URL]) -> Void
    let onAction: (BuiltinActionID) -> Void
    let onChange: () -> Void
    let dismiss: () -> Void

    @State private var page: Page = .root
    @State private var contentHeight: CGFloat = 260
    @State private var languageController = AppLanguageController.shared
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false
    @AppStorage(AppPreferences.appearanceModeKey)
    private var appearanceModeRaw = HydrogenAppearance.system.rawValue
    @AppStorage(AppPreferences.accentColorKey)
    private var accentColorRaw = HydrogenAccent.hydrogen.rawValue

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
        reduceShelfMotion
            || systemReduceMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var body: some View {
        let items = ShelfMenuHelpers.selectedItems(in: store)
        let urls = items.compactMap(\.fileURL)
        let applications = ShelfMenuHelpers.openWithApplications(for: urls)
        let sharingPayload = ShelfMenuHelpers.sharingItems(for: items)
        let services = ShelfMenuHelpers.sharingServices(for: sharingPayload)
        let sharingSections = ShelfSharingMenuPolicy.sections(for: services)
        let actions = BuiltinActionCatalog.availableActions(for: items)
        let actionSections = ShelfActionMenuPolicy.sections(from: actions)

        VStack(alignment: .leading, spacing: 0) {
            if page != .root {
                subpageHeader(title: subpageTitle)
                menuDivider
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
                    switch page {
                    case .root:
                        rootContent(
                            items: items,
                            urls: urls,
                            applications: applications,
                            sharingPayload: sharingPayload,
                            sharingSections: sharingSections,
                            actions: actions,
                            actionSections: actionSections
                        )
                    case .openWith:
                        openWithContent(urls: urls, applications: applications)
                    case .moreSharing:
                        moreSharingContent(
                            services: sharingSections.overflow,
                            sharingPayload: sharingPayload
                        )
                    case .allActions:
                        allActionsContent(sections: actionSections)
                    }
                }
                .padding(7)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    if height > 0 {
                        contentHeight = height
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(440, max(56, contentHeight)))
            .id(page)
            .transition(pageTransition)
        }
        .frame(width: 244)
        .animation(
            reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.28, dampingFraction: 0.84),
            value: page
        )
        .animation(
            reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.86),
            value: contentHeight
        )
        .onKeyPress(.escape) {
            if page != .root {
                page = .root
            } else {
                dismiss()
            }
            return .handled
        }
        .tint(accent)
        .preferredColorScheme(appearanceMode.preferredColorScheme)
        .environment(\.hydrogenAccent, accent)
        .environment(\.hydrogenReduceMotion, reduceMotion)
        .environment(languageController)
        .environment(\.locale, languageController.locale)
    }

    @ViewBuilder
    private func rootContent(
        items: [ShelfItemRecord],
        urls: [URL],
        applications: [URL],
        sharingPayload: [Any],
        sharingSections: ShelfSharingMenuSections<NSSharingService>,
        actions: Set<BuiltinActionID>,
        actionSections: ShelfActionMenuPolicy.Sections
    ) -> some View {
        if !applications.isEmpty {
            submenuTriggerRow(title: AppLocalization.string("Open With")) {
                Image(nsImage: ShelfMenuHelpers.applicationIcon(applications[0]))
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
            } action: {
                page = .openWith
            }
        }

        actionRow(title: AppLocalization.string("Show in Finder"), systemImage: "finder") {
            onRevealInFinder(urls)
        }
        .disabled(urls.isEmpty)

        actionRow(title: AppLocalization.string("Quick Look"), systemImage: "eye", action: onQuickLook)
            .disabled(urls.isEmpty)

        if !sharingSections.primary.isEmpty {
            menuDivider
            ForEach(Array(sharingSections.primary.enumerated()), id: \.offset) { _, service in
                sharingRow(service, sharingPayload: sharingPayload)
            }
            if !sharingSections.overflow.isEmpty {
                submenuTriggerRow(title: AppLocalization.string("More")) {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 12.5, weight: .semibold))
                } action: {
                    page = .moreSharing
                }
            }
        }

        menuDivider

        actionRow(
            title: AppLocalization.string("Add From Clipboard"),
            systemImage: "square.and.arrow.down",
            action: onAddClipboard
        )

        actionRow(
            title: ShelfMenuHelpers.copyTitle(for: items),
            systemImage: "document.on.document"
        ) {
            ShelfPasteboardWriter.write(items, to: .general)
        }

        if actions.contains(.copyTo) {
            actionRow(
                title: AppLocalization.string("Copy to…"),
                systemImage: BuiltinActionID.copyTo.symbolName
            ) {
                onAction(.copyTo)
            }
        }

        if actions.contains(.moveTo) {
            actionRow(
                title: AppLocalization.string("Move to…"),
                systemImage: BuiltinActionID.moveTo.symbolName
            ) {
                onAction(.moveTo)
            }
        }

        if !actionSections.isEmpty {
            submenuTriggerRow(title: AppLocalization.string("All Actions")) {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 13, weight: .semibold))
            } action: {
                page = .allActions
            }
        }

        menuDivider

        actionRow(title: AppLocalization.string("Clear Shelf"), systemImage: "xmark.bin") {
            store.remove(Set(store.shelf.items.map(\.id)))
            onChange()
        }

        actionRow(
            title: AppLocalization.string("Dock to Edge"),
            systemImage: "dock.rectangle",
            action: onDock
        )

        Button {
            dismiss()
            Task { @MainActor in
                // Allow AppKit NSPopover dismissal to settle before opening Customize.
                try? await Task.sleep(for: .milliseconds(150))
                store.isCustomizationPresented = true
            }
        } label: {
            Label(AppLocalization.string("Customize"), systemImage: "paintbrush.pointed.fill")
        }
        .buttonStyle(ShelfPopoverRowStyle(dismiss: {}))

        menuDivider

        actionRow(title: AppLocalization.string("Settings…"), systemImage: "gearshape") {
            AppServices.openSettings?()
        }
    }

    @ViewBuilder
    private func openWithContent(urls: [URL], applications: [URL]) -> some View {
        ForEach(applications, id: \.self) { applicationURL in
            Button {
                ShelfMenuHelpers.open(urls, with: applicationURL)
            } label: {
                Label {
                    Text(ShelfMenuHelpers.applicationName(applicationURL))
                        .lineLimit(1)
                        .truncationMode(.tail)
                } icon: {
                    Image(nsImage: ShelfMenuHelpers.applicationIcon(applicationURL))
                        .resizable()
                        .scaledToFit()
                        .frame(width: 16, height: 16)
                }
            }
            .buttonStyle(ShelfPopoverRowStyle(dismiss: dismiss))
        }
    }

    @ViewBuilder
    private func moreSharingContent(
        services: [NSSharingService],
        sharingPayload: [Any]
    ) -> some View {
        ForEach(Array(services.enumerated()), id: \.offset) { _, service in
            sharingRow(service, sharingPayload: sharingPayload)
        }
    }

    @ViewBuilder
    private func allActionsContent(sections: ShelfActionMenuPolicy.Sections) -> some View {
        if !sections.text.isEmpty {
            sectionHeading(AppLocalization.string("Text Actions"))
            ForEach(sections.text, id: \.rawValue) { action in
                actionRow(title: action.displayTitle, systemImage: action.symbolName) {
                    onAction(action)
                }
            }
        }
        if !sections.image.isEmpty {
            if !sections.text.isEmpty { menuDivider }
            sectionHeading(AppLocalization.string("Image Actions"))
            ForEach(sections.image, id: \.rawValue) { action in
                actionRow(title: action.displayTitle, systemImage: action.symbolName) {
                    onAction(action)
                }
            }
        }
        if !sections.general.isEmpty {
            if !sections.text.isEmpty || !sections.image.isEmpty { menuDivider }
            sectionHeading(AppLocalization.string("General Actions"))
            ForEach(sections.general, id: \.rawValue) { action in
                actionRow(title: action.displayTitle, systemImage: action.symbolName) {
                    onAction(action)
                }
            }
        }
    }

    private func actionRow(
        title: String,
        systemImage: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: systemImage)
        }
        .buttonStyle(ShelfPopoverRowStyle(dismiss: dismiss))
    }

    private func sharingRow(
        _ service: NSSharingService,
        sharingPayload: [Any]
    ) -> some View {
        Button {
            service.perform(withItems: sharingPayload)
        } label: {
            Label {
                Text(service.title)
                    .lineLimit(1)
                    .truncationMode(.tail)
            } icon: {
                Image(nsImage: service.image)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 16, height: 16)
            }
        }
        .buttonStyle(ShelfPopoverRowStyle(dismiss: dismiss))
    }

    private func submenuTriggerRow<Icon: View>(
        title: String,
        @ViewBuilder icon: () -> Icon,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 9) {
                icon()
                    .frame(width: 18, height: 18)
                Text(title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.tertiary)
            }
            .font(.system(size: 12.5, weight: .medium, design: .rounded))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 10)
            .padding(.vertical, 6.5)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(Color.primary)
        .modifier(ShelfMenuHoverEffect())
    }

    private func subpageHeader(title: String) -> some View {
        Button {
            page = .root
        } label: {
            HStack(spacing: 7) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(accent)
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .modifier(ShelfMenuHoverEffect())
        .padding(.horizontal, 7)
        .padding(.top, 7)
        .padding(.bottom, 3)
    }

    private func sectionHeading(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 11, weight: .semibold, design: .rounded))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.top, 5)
            .padding(.bottom, 2)
    }

    private var menuDivider: some View {
        Divider()
            .opacity(0.14)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
    }

    private var subpageTitle: String {
        switch page {
        case .root: ""
        case .openWith: AppLocalization.string("Open With")
        case .moreSharing: AppLocalization.string("More")
        case .allActions: AppLocalization.string("All Actions")
        }
    }

    private var pageTransition: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .opacity.combined(with: .scale(scale: 0.98))
    }
}

struct ShelfPopoverRowStyle: PrimitiveButtonStyle {
    let dismiss: () -> Void

    func makeBody(configuration: Configuration) -> some View {
        ShelfPopoverRow(configuration: configuration, dismiss: dismiss)
    }
}

private struct ShelfPopoverRow: View {
    let configuration: PrimitiveButtonStyleConfiguration
    let dismiss: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button {
            dismiss()
            // Let the menu close before presenting a picker or customization popover.
            Task { @MainActor in
                await Task.yield()
                configuration.trigger()
            }
        } label: {
            configuration.label
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .labelStyle(ShelfActionLabelStyle())
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 10)
                .padding(.vertical, 6.5)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .foregroundStyle(isEnabled ? Color.primary : Color.secondary.opacity(0.55))
        .modifier(ShelfMenuHoverEffect())
    }
}

struct ShelfActionLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(alignment: .center, spacing: 9) {
            configuration.icon
                .font(.system(size: 12.5, weight: .semibold))
                .frame(width: 18, height: 18)
            configuration.title
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }
}

/// Match Nexora's glass dropdown menu while keeping the row's hit target stationary.
private struct ShelfMenuHoverEffect: ViewModifier {
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false

    private var reduceMotion: Bool {
        systemReduceMotion
            || reduceShelfMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    func body(content: Content) -> some View {
        let activeHover = isHovered && isEnabled
        content
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(
                        activeHover
                            ? accent.opacity(colorScheme == .dark ? 0.18 : 0.11)
                            : .clear
                    )
            }
            .scaleEffect(activeHover && !reduceMotion ? 1.015 : 1)
            .animation(
                reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.80),
                value: isHovered
            )
            .frame(maxWidth: .infinity)
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .onHover { isHovered = $0 }
    }
}
