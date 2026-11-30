import SwiftUI

struct GeneralSettingsView: View {
    @Bindable var languageController: AppLanguageController
    @Bindable var launchAtLogin: LaunchAtLoginSettings
    @Binding var glassBlurStrength: Double
    @Binding var appearanceMode: HydrogenAppearance
    @Binding var accentChoice: HydrogenAccent
    let accent: Color

    var body: some View {
        SettingsPage(
            "General",
            subtitle: "Choose Hydrogen's language and startup behavior."
        ) {
            SettingsGroup("Glass Appearance", symbol: "square.on.square") {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Adjust the frosting intensity of Hydrogen's glass surfaces.")
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text("Blur Strength")
                                .font(.system(size: 12.5, weight: .bold, design: .rounded))
                            Spacer()
                            Text(glassBlurStrength, format: .percent.precision(.fractionLength(0)))
                                .font(.system(size: 12, design: .monospaced))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                        Slider(value: $glassBlurStrength, in: 0...1, step: 0.05)
                            .accessibilityLabel(Text("Blur Strength"))
                            .accessibilityValue(
                                glassBlurStrength.formatted(.percent.precision(.fractionLength(0)))
                            )
                    }

                    HStack(alignment: .center, spacing: 12) {
                        Text("Follows macOS Reduce Transparency when enabled.")
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 8)
                        HydrogenLiquidActionButton(
                            title: "Reset",
                            tint: accent.opacity(0.20),
                            compact: true
                        ) {
                            glassBlurStrength = AppPreferences.defaultGlassBlurStrength
                        }
                        .disabled(glassBlurStrength == AppPreferences.defaultGlassBlurStrength)
                    }
                }
                .padding(16)
            }

            SettingsGroup("Appearance", symbol: "paintbrush") {
                HStack(spacing: 14) {
                    Text("Color Scheme")
                        .font(.system(size: 12.5, weight: .bold, design: .rounded))
                    Spacer(minLength: 12)
                    HydrogenPillSegment(
                        values: HydrogenAppearance.allCases,
                        selection: $appearanceMode
                    ) { $0.localizedTitle }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 11)

                SettingsCardDivider()

                HydrogenAccentColorPicker(
                    title: "Accent Color",
                    selectedLabel: AppLocalization.string("Selected"),
                    selection: $accentChoice
                )
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }

            SettingsGroup("Language & Startup", symbol: "globe") {
                SettingsCardRow(
                    title: "Language",
                    subtitle: "Language & Region"
                ) {
                    SettingsGlassPicker(
                        title: "Language",
                        headerSymbol: "globe",
                        selection: $languageController.selection,
                        options: AppLanguage.allCases.map {
                            .init(value: $0, title: $0.nativeName)
                        }
                    )
                    .frame(width: 184)
                }

                SettingsCardDivider()

                SettingsCardRow(
                    title: "Launch Hydrogen at login",
                    subtitle: "Startup"
                ) {
                    HydrogenLiquidToggle(
                        isOn: Binding(
                            get: { launchAtLogin.isEnabled },
                            set: { enabled in
                                launchAtLogin.setEnabled(enabled)
                            }
                        ),
                        label: "Launch Hydrogen at login"
                    )
                }
            }
        }
    }
}
