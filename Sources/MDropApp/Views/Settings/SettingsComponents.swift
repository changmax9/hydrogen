import AppKit
import SwiftUI

struct SettingsPage<Content: View>: View {
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey
    let content: Content

    init(
        _ title: LocalizedStringKey,
        subtitle: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.subtitle = subtitle
        self.content = content()
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.system(size: 23, weight: .bold, design: .rounded))
                    Text(subtitle)
                        .font(.system(size: 12, weight: .semibold, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.bottom, 2)

                content
            }
            .padding(.horizontal, 26)
            .padding(.top, 34)
            .padding(.bottom, 32)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .scrollIndicators(.hidden)
        .frame(
            minWidth: SettingsLayout.detailMinimumWidth,
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }
}

struct SettingsGroup<Content: View>: View {
    let title: LocalizedStringKey
    let symbol: String
    let content: Content

    init(
        _ title: LocalizedStringKey,
        symbol: String,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.symbol = symbol
        self.content = content()
    }

    var body: some View {
        HydrogenGlassCard(radius: SettingsLayout.cardCornerRadius, padding: 0) {
            VStack(spacing: 0) {
                Label(title, systemImage: symbol)
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                Divider().opacity(0.12)
                content
            }
        }
    }
}

struct SettingsCard<Content: View>: View {
    let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HydrogenGlassCard(radius: SettingsLayout.cardCornerRadius, padding: 0) {
            VStack(spacing: 0) {
                content
            }
        }
    }
}

struct SettingsCardRow<Trailing: View>: View {
    let systemImage: String?
    let title: LocalizedStringKey
    let subtitle: LocalizedStringKey?
    let trailing: Trailing

    init(
        systemImage: String? = nil,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil,
        @ViewBuilder trailing: () -> Trailing
    ) {
        self.systemImage = systemImage
        self.title = title
        self.subtitle = subtitle
        self.trailing = trailing()
    }

    var body: some View {
        HStack(spacing: 12) {
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.tint)
                    .frame(width: 22, height: 22)
                    .accessibilityHidden(true)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))

                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            Spacer(minLength: 14)

            trailing
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .contentShape(.rect)
    }
}

extension SettingsCardRow where Trailing == EmptyView {
    init(
        systemImage: String? = nil,
        title: LocalizedStringKey,
        subtitle: LocalizedStringKey? = nil
    ) {
        self.init(
            systemImage: systemImage,
            title: title,
            subtitle: subtitle
        ) {
            EmptyView()
        }
    }
}

struct SettingsValueRow: View {
    let title: LocalizedStringKey
    let value: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 18) {
            Text(title)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
            Spacer()
            Text(verbatim: value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

struct SettingsLegalNotice: View {
    let title: LocalizedStringKey
    let text: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.system(size: 12, weight: .bold, design: .rounded))
            Text(text)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.vertical, 11)
    }
}

struct SettingsCardDivider: View {
    var body: some View {
        Divider()
            .opacity(0.12)
    }
}

struct SettingsShortcutBadge: View {
    let value: String

    var body: some View {
        Text(verbatim: value)
            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .modifier(HydrogenControlGlass(radius: 8))
    }
}

struct SettingsAppIdentityView: View {
    var body: some View {
        HStack(spacing: 10) {
            appIcon

            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: "Hydrogen")
                    .font(.system(size: 13, weight: .bold, design: .rounded))
                Text(verbatim: "v\(shortVersion)")
                    .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .modifier(HydrogenTileGlassSurface(radius: 14, interactive: false))
    }

    @ViewBuilder
    private var appIcon: some View {
        if let image = BrandAssets.applicationIcon() {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: 30, height: 30)
        } else {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: 20, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .frame(width: 30, height: 30)
        }
    }

    private var shortVersion: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "—"
    }
}

/// Nexora-inspired glass selection control with rotating chevron and keyboard-navigable popover.
struct SettingsGlassPicker<Value: Hashable>: View {
    struct Option: Identifiable {
        let value: Value
        let title: String
        var symbol: String? = nil
        var id: Value { value }
    }

    let title: LocalizedStringKey
    var headerSymbol: String = "list.bullet"
    @Binding var selection: Value
    let options: [Option]
    @State private var isPresented = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion

    var body: some View {
        let palette = HydrogenGlassPalette(colorScheme: colorScheme, accent: accent)
        let selectedTitle = options.first { $0.value == selection }?.title ?? ""
        Button { isPresented.toggle() } label: {
            HStack(spacing: 10) {
                Text(selectedTitle)
                    .foregroundStyle(palette.primaryText)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(palette.secondaryText)
                    .rotationEffect(.degrees(isPresented ? 180 : 0))
            }
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .padding(.horizontal, 13)
            .frame(height: 34)
            .contentShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .buttonStyle(HydrogenLiquidGlassButtonStyle(radius: 12))
        .animation(reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.80), value: isPresented)
        .accessibilityLabel(Text(title))
        .accessibilityValue(selectedTitle)
        .popover(isPresented: $isPresented, arrowEdge: .top) {
            SettingsGlassPickerPopover(
                title: title,
                headerSymbol: headerSymbol,
                selection: $selection,
                options: options
            ) {
                isPresented = false
            }
            .tint(accent)
            .accentColor(accent)
            .environment(\.hydrogenAccent, accent)
            .environment(\.hydrogenReduceMotion, reduceMotion)
        }
    }
}

private struct SettingsGlassPickerPopover<Value: Hashable>: View {
    let title: LocalizedStringKey
    let headerSymbol: String
    @Binding var selection: Value
    let options: [SettingsGlassPicker<Value>.Option]
    let dismiss: () -> Void
    @State private var highlightedValue: Value?
    @FocusState private var keyboardFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: headerSymbol)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        ForEach(options) { option in
                            SettingsGlassPickerRow(
                                title: option.title,
                                symbol: option.symbol,
                                selected: selection == option.value,
                                highlighted: highlightedValue == option.value
                            ) {
                                selection = option.value
                                dismiss()
                            }
                            .id(option.value)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
                .onChange(of: highlightedValue) { _, value in
                    if let value { proxy.scrollTo(value) }
                }
            }
        }
        .padding(8)
        .frame(width: 248, height: min(380, CGFloat(options.count) * 32 + 52))
        .focusable(true, interactions: .edit)
        .focusEffectDisabled()
        .focused($keyboardFocused)
        .task {
            highlightedValue = selection
            keyboardFocused = true
        }
        .onKeyPress(.return) {
            if let highlightedValue { selection = highlightedValue }
            dismiss()
            return .handled
        }
        .onKeyPress(.upArrow) { moveFocus(by: -1); return .handled }
        .onKeyPress(.downArrow) { moveFocus(by: 1); return .handled }
        .onKeyPress(.escape) { dismiss(); return .handled }
    }

    private func moveFocus(by offset: Int) {
        guard !options.isEmpty else { return }
        let current = options.firstIndex { $0.value == (highlightedValue ?? selection) } ?? 0
        highlightedValue = options[(current + offset + options.count) % options.count].value
    }
}

private struct SettingsGlassPickerRow: View {
    let title: String
    let symbol: String?
    let selected: Bool
    let highlighted: Bool
    let action: () -> Void
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion
    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(selected ? accent : .secondary)
                        .frame(width: 16)
                }
                Text(title)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .bold))
                    .opacity(selected ? 1 : 0)
            }
            .font(.system(size: 12, weight: selected ? .semibold : .medium, design: .rounded))
            .foregroundStyle(selected ? accent : .primary)
            .padding(.horizontal, 12)
            .frame(height: 30)
            .background {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(selected ? accent.opacity(0.14) : Color.primary.opacity(isHovering || highlighted ? 0.09 : 0))
            }
            .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .scaleEffect(isHovering && !reduceMotion ? 1.015 : 1)
        .animation(reduceMotion ? nil : .spring(response: 0.25, dampingFraction: 0.82), value: isHovering)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
