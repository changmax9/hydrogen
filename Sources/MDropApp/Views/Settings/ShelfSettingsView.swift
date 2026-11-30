import MDropCore
import SwiftUI

struct ShelfActivationSettingsView: View {
    @Binding var shakeEnabled: Bool
    @Binding var shakeSensitivity: Double
    @Binding var menuBarDropEnabled: Bool
    @Binding var notchDropEnabled: Bool

    var body: some View {
        SettingsPage(
            "Shelf Activation",
            subtitle: "Choose how Hydrogen creates shelves while you drag."
        ) {
            SettingsGroup("Drag & Gestures", symbol: "cursorarrow.motionlines") {
                SettingsCardRow(
                    title: "Activate with shake gesture",
                    subtitle: "Shake cursor while dragging."
                ) {
                    HydrogenLiquidToggle(
                        isOn: $shakeEnabled,
                        label: "Activate with shake gesture"
                    )
                }

                SettingsCardDivider()

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Sensitivity")
                            .font(.system(size: 12.5, weight: .bold, design: .rounded))
                        Spacer()
                        Text(shakeSensitivity, format: .percent.precision(.fractionLength(0)))
                            .font(.system(size: 12, design: .monospaced))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Slider(value: $shakeSensitivity, in: 0...1, step: 0.05)
                        .disabled(!shakeEnabled)
                        .accessibilityLabel(Text("Sensitivity"))
                        .accessibilityValue(
                            shakeSensitivity.formatted(.percent.precision(.fractionLength(0)))
                        )
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .opacity(shakeEnabled ? 1 : 0.5)

                SettingsCardDivider()

                SettingsCardRow(title: "Drop to menu bar") {
                    HydrogenLiquidToggle(
                        isOn: $menuBarDropEnabled,
                        label: "Drop to menu bar"
                    )
                }

                SettingsCardDivider()

                SettingsCardRow(title: "Drop to MacBook notch") {
                    HydrogenLiquidToggle(
                        isOn: $notchDropEnabled,
                        label: "Drop to MacBook notch"
                    )
                }
            }

            SettingsGroup("Keyboard Shortcuts", symbol: "command") {
                shortcutRow(
                    title: "New Shelf",
                    symbol: "plus.rectangle.on.rectangle",
                    shortcut: "⌥⇧Space"
                )
                SettingsCardDivider()
                shortcutRow(
                    title: "Clipboard Shelf",
                    symbol: "clipboard",
                    shortcut: "⌥⇧A"
                )
                SettingsCardDivider()
                shortcutRow(
                    title: "Select Shelf",
                    symbol: "rectangle.and.hand.point.up.left",
                    shortcut: "⌥⇧S"
                )
            }

            if !hotKeyRegistrationFailures.isEmpty {
                SettingsCard {
                    SettingsCardRow(
                        systemImage: "exclamationmark.triangle.fill",
                        title: "Some shortcuts are already used by another app."
                    )
                    .foregroundStyle(.orange)
                }
            }
        }
    }

    private func shortcutRow(
        title: LocalizedStringKey,
        symbol: String,
        shortcut: String
    ) -> some View {
        SettingsCardRow(
            systemImage: symbol,
            title: title
        ) {
            SettingsShortcutBadge(value: shortcut)
        }
    }

    private var hotKeyRegistrationFailures: [String] {
        UserDefaults.standard.stringArray(
            forKey: "hotKeyRegistrationFailures"
        ) ?? []
    }
}

struct ShelfInteractionSettingsView: View {
    @Binding var activateNewShelves: Bool
    @Binding var alwaysCopyDraggedItems: Bool
    @Binding var reduceShelfMotion: Bool
    @Binding var instantActionSlot1: String
    @Binding var instantActionSlot2: String
    @Binding var instantActionSlot3: String
    @Binding var instantActionSlot4: String
    let accent: Color

    var body: some View {
        SettingsPage(
            "Shelf Interaction",
            subtitle: "Control how shelves move and respond while you work."
        ) {
            SettingsGroup("Behavior & Motion", symbol: "rectangle.and.hand.point.up.left") {
                SettingsCardRow(
                    title: "Activate new shelves",
                    subtitle: "Allow shelf keyboard shortcuts immediately"
                ) {
                    HydrogenLiquidToggle(
                        isOn: $activateNewShelves,
                        label: "Activate new shelves"
                    )
                }

                SettingsCardDivider()

                SettingsCardRow(
                    title: "Always copy items when dragging out",
                    subtitle: "Hold modifiers no longer changes the operation"
                ) {
                    HydrogenLiquidToggle(
                        isOn: $alwaysCopyDraggedItems,
                        label: "Always copy items when dragging out"
                    )
                }

                SettingsCardDivider()

                SettingsCardRow(
                    title: "Reduce Hydrogen motion",
                    subtitle: "Motion"
                ) {
                    HydrogenLiquidToggle(
                        isOn: $reduceShelfMotion,
                        label: "Reduce Hydrogen motion"
                    )
                }
            }

            SettingsGroup("Instant Actions", symbol: "bolt.fill") {
                HStack(alignment: .center, spacing: 12) {
                    Text("After adding items, hover the lightning button to reveal four shortcuts.")
                        .font(.system(size: 11.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 8)
                    HydrogenLiquidActionButton(
                        title: "Restore Defaults",
                        tint: accent.opacity(0.20),
                        compact: true
                    ) {
                        restoreInstantActionDefaults()
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)

                SettingsCardDivider()

                instantActionPickerRow(
                    title: "Action 1",
                    selection: $instantActionSlot1
                )

                SettingsCardDivider()

                instantActionPickerRow(
                    title: "Action 2",
                    selection: $instantActionSlot2
                )

                SettingsCardDivider()

                instantActionPickerRow(
                    title: "Action 3",
                    selection: $instantActionSlot3
                )

                SettingsCardDivider()

                instantActionPickerRow(
                    title: "Action 4",
                    selection: $instantActionSlot4
                )
            }
        }
    }

    private func instantActionPickerRow(
        title: LocalizedStringKey,
        selection: Binding<String>
    ) -> some View {
        let action = selectedAction(for: selection)
        return SettingsCardRow(
            systemImage: action.symbolName,
            title: title
        ) {
            SettingsGlassPicker(
                title: title,
                headerSymbol: "bolt.fill",
                selection: selection,
                options: BuiltinActionID.allCases.map {
                    .init(value: $0.rawValue, title: $0.displayTitle, symbol: $0.symbolName)
                }
            )
            .frame(width: 196)
        }
    }

    private func selectedAction(
        for selection: Binding<String>
    ) -> BuiltinActionID {
        BuiltinActionID(rawValue: selection.wrappedValue)
            ?? .systemShare
    }

    private func restoreInstantActionDefaults() {
        let defaults = AppPreferences.defaultInstantActionIDs
        instantActionSlot1 = defaults[0].rawValue
        instantActionSlot2 = defaults[1].rawValue
        instantActionSlot3 = defaults[2].rawValue
        instantActionSlot4 = defaults[3].rawValue
    }
}
