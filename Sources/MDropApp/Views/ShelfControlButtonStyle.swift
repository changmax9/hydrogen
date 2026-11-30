import AppKit
import SwiftUI

/// Tactile Apple-style button microinteraction with immediate pointer-down response
/// and interruptible spring hover/press curves. Layout and hit target stay stationary
/// while only the visible label animates.
struct ShelfControlButtonStyle: ButtonStyle {
    var hoverScale: CGFloat = 1.055
    var pressedScale: CGFloat = 0.90
    var hoverLift: CGFloat = -1.0

    func makeBody(configuration: Configuration) -> some View {
        ShelfControlButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            hoverScale: hoverScale,
            pressedScale: pressedScale,
            hoverLift: hoverLift
        )
    }
}

private struct ShelfControlButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let hoverScale: CGFloat
    let pressedScale: CGFloat
    let hoverLift: CGFloat
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false

    private var reduceMotion: Bool {
        systemReduceMotion
            || reduceShelfMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    var body: some View {
        let active = isEnabled
        let scale: CGFloat = reduceMotion || !active
            ? 1
            : (isPressed ? pressedScale : (isHovered ? hoverScale : 1))
        let yOffset: CGFloat = isHovered && !isPressed && !reduceMotion && active
            ? hoverLift
            : 0

        label
            .scaleEffect(scale)
            .offset(y: yOffset)
            .brightness(active ? (isPressed ? -0.02 : (isHovered ? 0.04 : 0)) : 0)
            .opacity(active ? (isPressed ? 0.88 : 1) : 0.42)
            .animation(
                reduceMotion ? .easeOut(duration: 0.08) : .spring(response: 0.18, dampingFraction: 0.68),
                value: isPressed
            )
            .animation(
                reduceMotion ? .easeOut(duration: 0.08) : .spring(response: 0.24, dampingFraction: 0.74),
                value: isHovered
            )
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}

/// Shared optical Liquid Glass specular rim used on floating controls and pills.
struct ShelfSpecularRim<S: InsettableShape>: View {
    let shape: S
    var intensity: Double = 1.0
    var tint: Color? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        if !reduceTransparency {
            ZStack {
                shape.strokeBorder(
                    LinearGradient(
                        colors: [
                            Color.white.opacity((colorScheme == .dark ? 0.28 : 0.72) * intensity),
                            Color.white.opacity((colorScheme == .dark ? 0.04 : 0.10) * intensity),
                            Color.white.opacity((colorScheme == .dark ? 0.10 : 0.28) * intensity)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: 0.75
                )

                if let tint {
                    shape.strokeBorder(
                        tint.opacity((colorScheme == .dark ? 0.42 : 0.34) * intensity),
                        lineWidth: 0.9
                    )
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

/// One native glass layer per control, with an optical specular rim and opaque accessibility fallback.
struct ShelfGlassSurface<S: InsettableShape>: ViewModifier {
    let shape: S
    var interactive = false
    var clear = false
    var rimIntensity: Double = 0.85
    var rimTint: Color? = nil
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @AppStorage(AppPreferences.reduceMotionKey) private var reduceShelfMotion = false

    private var reduceMotion: Bool {
        systemReduceMotion
            || reduceShelfMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    func body(content: Content) -> some View {
        Group {
            if reduceTransparency {
                content.background(Color(nsColor: .windowBackgroundColor), in: shape)
            } else {
                content.glassEffect(
                    (clear ? Glass.clear : Glass.regular).interactive(interactive && !reduceMotion),
                    in: shape
                )
            }
        }
        .overlay {
            if contrast == .increased || reduceTransparency {
                shape.strokeBorder(Color.primary.opacity(0.35), lineWidth: 1)
                    .allowsHitTesting(false)
            } else if rimIntensity > 0 {
                ShelfSpecularRim(shape: shape, intensity: rimIntensity, tint: rimTint)
            }
        }
    }
}
