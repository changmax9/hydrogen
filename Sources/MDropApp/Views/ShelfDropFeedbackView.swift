import AppKit
import MDropCore
import SwiftUI

struct ShelfDropFeedbackView: View {
    @Bindable var store: ShelfStore
    let cornerRadius: CGFloat
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false

    private var isActive: Bool { store.isReceivingDrop || store.isImporting }
    private var reduceMotion: Bool {
        systemReduceMotion
            || reduceShelfMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var body: some View {
        ZStack {
            if isActive {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(accent.opacity(colorScheme == .dark ? 0.14 : 0.08))
                    .transition(.opacity)

                VStack(spacing: 8) {
                    ZStack {
                        Circle()
                            .fill(accent.opacity(colorScheme == .dark ? 0.24 : 0.14))
                            .frame(width: 44, height: 44)

                        if store.isImporting {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: "tray.and.arrow.down.fill")
                                .font(.system(size: 19, weight: .semibold))
                                .foregroundStyle(accent)
                                .symbolEffect(
                                    .bounce.down,
                                    options: .nonRepeating,
                                    value: reduceMotion ? false : store.isReceivingDrop
                                )
                        }
                    }

                    Text(
                        store.isImporting
                            ? AppLocalization.string("Adding items…")
                            : AppLocalization.string("Release to add")
                    )
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
                    .multilineTextAlignment(.center)

                    if !store.isImporting, store.targetedItemCount > 1 {
                        Text(AppLocalization.format("%lld Items", Int64(store.targetedItemCount)))
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 3)
                            .background {
                                Capsule(style: .continuous)
                                    .fill(accent.opacity(colorScheme == .dark ? 0.18 : 0.12))
                            }
                    }
                }
                .padding(14)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .opacity.combined(with: .scale(scale: 0.90))
                )
            } else if let receipt = store.dropReceipt {
                VStack {
                    HStack(spacing: 4) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(accent)
                        Text(verbatim: "+\(receipt.count)")
                            .font(.system(size: 11.5, weight: .bold, design: .rounded))
                            .monospacedDigit()
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .modifier(
                        ShelfGlassSurface(
                            shape: Capsule(),
                            interactive: false,
                            rimIntensity: 0.9,
                            rimTint: accent
                        )
                    )
                    .padding(.top, 18)
                    Spacer(minLength: 0)
                }
                .id(receipt.id)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .opacity
                            .combined(with: .scale(scale: 0.84))
                            .combined(with: .offset(y: -6))
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(
            reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.26, bounce: 0.18),
            value: isActive
        )
        .animation(
            reduceMotion ? .easeOut(duration: 0.12) : .spring(duration: 0.28, bounce: 0.22),
            value: store.dropReceipt?.id
        )
        .accessibilityElement(children: .combine)
    }
}
