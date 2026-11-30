import AppKit
import MDropCore
import SwiftUI

struct ShelfCustomizationView: View {
    @Bindable var store: ShelfStore
    let onChange: () -> Void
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
        let palette = HydrogenGlassPalette(colorScheme: resolvedColorScheme, accent: accent)

        VStack(alignment: .leading, spacing: 13) {
            HStack(spacing: 8) {
                Image(systemName: "paintbrush.pointed.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(accent)
                Text("Customize")
                    .font(.system(size: 13.5, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                Spacer(minLength: 0)
            }

            HStack(spacing: 12) {
                Text("Shelf Name")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                Spacer(minLength: 0)
                TextField(
                    "Shelf Name",
                    text: $store.shelf.name,
                    prompt: Text(store.shelf.items.count == 1 ? store.shelf.items[0].displayName : "")
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, weight: .medium, design: .rounded))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .frame(width: 176)
                .modifier(HydrogenControlGlass(radius: 10))
            }

            Divider()
                .opacity(0.14)

            toggleRow(
                title: "Always Show Indicator",
                isOn: Binding(
                    get: { store.shelf.alwaysShowsIndicator ?? false },
                    set: { store.shelf.alwaysShowsIndicator = $0 }
                ),
                palette: palette
            )

            HStack(alignment: .top, spacing: 12) {
                Text("Indicator Color")
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    .foregroundStyle(palette.primaryText)
                    .padding(.top, 4)
                    .frame(maxWidth: .infinity, alignment: .leading)

                LazyVGrid(
                    columns: Array(repeating: GridItem(.fixed(24), spacing: 7), count: 5),
                    spacing: 7
                ) {
                    ForEach(ShelfColorTag.allCases, id: \.self) { tag in
                        let isSelected = store.shelf.colorTag == tag
                        Button {
                            withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.72)) {
                                store.shelf.colorTag = tag
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .fill(Color(nsColor: tag.indicatorNSColor))
                                if isSelected {
                                    Image(systemName: "checkmark")
                                        .font(.system(size: 9, weight: .heavy))
                                        .foregroundStyle(.white)
                                        .shadow(color: .black.opacity(0.32), radius: 1, y: 0.5)
                                }
                            }
                            .frame(width: 19, height: 19)
                            .padding(2.5)
                            .overlay {
                                Circle().strokeBorder(
                                    isSelected ? palette.primaryText : palette.cardStroke,
                                    lineWidth: isSelected ? 1.6 : 0.75
                                )
                            }
                            .contentShape(.circle)
                        }
                        .buttonStyle(ShelfControlButtonStyle(hoverScale: 1.12, pressedScale: 0.90, hoverLift: -1))
                        .help(tag.localizedColorName)
                        .accessibilityLabel(tag.localizedColorName)
                        .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
                .fixedSize()
            }

            Divider()
                .opacity(0.14)

            toggleRow(
                title: "Pin Shelf",
                isOn: $store.shelf.isPinned,
                palette: palette
            )

            toggleRow(
                title: "Keep Shelf in Own Space",
                isOn: Binding(
                    get: { store.shelf.keepsInOwnSpace ?? false },
                    set: { store.shelf.keepsInOwnSpace = $0 }
                ),
                palette: palette
            )

            Text("These preferences apply only to this shelf.")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(palette.secondaryText)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(width: 326)
        .tint(accent)
        .preferredColorScheme(appearanceMode.preferredColorScheme)
        .environment(\.hydrogenAccent, accent)
        .environment(\.hydrogenReduceMotion, reduceMotion)
        .environment(languageController)
        .environment(\.locale, languageController.locale)
        .onChange(of: store.shelf) { old, new in
            guard old.name != new.name || old.colorTag != new.colorTag
                || old.isPinned != new.isPinned
                || old.alwaysShowsIndicator != new.alwaysShowsIndicator
                || old.keepsInOwnSpace != new.keepsInOwnSpace
            else { return }
            store.shelf.modifiedAt = .now
            onChange()
        }
    }

    private func toggleRow(
        title: LocalizedStringKey,
        isOn: Binding<Bool>,
        palette: HydrogenGlassPalette
    ) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                .foregroundStyle(palette.primaryText)
            Spacer(minLength: 8)
            HydrogenLiquidToggle(isOn: isOn, label: title, tint: accent)
        }
    }
}

extension ShelfColorTag {
    var indicatorNSColor: NSColor {
        switch self {
        case .none: .systemGray
        case .red: .systemRed
        case .orange: .systemOrange
        case .yellow: .systemYellow
        case .green: .systemGreen
        case .mint: .systemMint
        case .blue: .systemBlue
        case .purple: .systemPurple
        case .pink: .systemPink
        case .brown: .systemBrown
        }
    }

    var localizedColorName: String {
        let key = switch self {
        case .none: "Gray"
        case .red: "Red"
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .mint: "Mint"
        case .blue: "Blue"
        case .purple: "Purple"
        case .pink: "Pink"
        case .brown: "Brown"
        }
        return AppLocalization.string(key)
    }
}
