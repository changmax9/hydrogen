import AppKit
import SwiftUI

struct HydrogenGlassAppearance: Equatable, Sendable {
    static let defaultBlurStrength = AppPreferences.defaultGlassBlurStrength
    let blurStrength: Double

    init(blurStrength: Double = defaultBlurStrength) {
        self.blurStrength = AppPreferences.normalizedGlassBlurStrength(blurStrength)
    }
}

private struct HydrogenGlassAppearanceKey: EnvironmentKey {
    static let defaultValue = HydrogenGlassAppearance()
}

private struct HydrogenReduceMotionKey: EnvironmentKey {
    static let defaultValue = false
}

private struct HydrogenAccentKey: EnvironmentKey {
    static let defaultValue = HydrogenAccent.hydrogen.color(for: .light)
}

extension EnvironmentValues {
    var hydrogenGlassAppearance: HydrogenGlassAppearance {
        get { self[HydrogenGlassAppearanceKey.self] }
        set { self[HydrogenGlassAppearanceKey.self] = newValue }
    }

    var hydrogenReduceMotion: Bool {
        get { self[HydrogenReduceMotionKey.self] }
        set { self[HydrogenReduceMotionKey.self] = newValue }
    }

    var hydrogenAccent: Color {
        get { self[HydrogenAccentKey.self] }
        set { self[HydrogenAccentKey.self] = newValue }
    }
}

enum HydrogenGlassCardMotion {
    static func scale(isHovering: Bool, reduceMotion: Bool) -> Double {
        guard !reduceMotion else { return 1 }
        return isHovering ? 1.004 : 1
    }

    static func verticalOffset(isHovering: Bool, reduceMotion: Bool) -> Double {
        guard !reduceMotion else { return 0 }
        return isHovering ? -1 : 0
    }

    static func shadowOpacity(isHovering: Bool, reduceMotion: Bool) -> Double {
        guard isHovering else { return 0 }
        return reduceMotion ? 0.08 : 0.12
    }
}

enum HydrogenControlMotion {
    static let minimumHitTarget: CGFloat = 40

    static func scale(
        isHovering: Bool,
        isPressed: Bool,
        reduceMotion: Bool,
        hoverScale: Double = 1.025,
        pressedScale: Double = 0.975
    ) -> Double {
        guard !reduceMotion else { return 1 }
        if isPressed { return pressedScale }
        return isHovering ? hoverScale : 1
    }
}

struct HydrogenGlassPalette {
    let colorScheme: ColorScheme
    let accent: Color

    init(colorScheme: ColorScheme, accent: Color = .accentColor) {
        self.colorScheme = colorScheme
        self.accent = accent
    }

    var background: Color {
        colorScheme == .dark ? .black : .white
    }

    var cardFill: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.055)
            : Color.black.opacity(0.035)
    }

    var cardStroke: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.16)
            : Color.black.opacity(0.14)
    }

    var primaryText: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.96)
            : Color.black.opacity(0.94)
    }

    var secondaryText: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.70)
            : Color.black.opacity(0.68)
    }

    var tertiaryText: Color {
        colorScheme == .dark
            ? Color.white.opacity(0.46)
            : Color.black.opacity(0.48)
    }

    var railSelection: Color {
        accent.opacity(colorScheme == .dark ? 0.22 : 0.16)
    }

    var selectionTrack: Color {
        accent.opacity(colorScheme == .dark ? 0.08 : 0.07)
    }

    var selectionFill: Color {
        accent.opacity(colorScheme == .dark ? 0.26 : 0.18)
    }

    var selectionHover: Color {
        accent.opacity(colorScheme == .dark ? 0.12 : 0.10)
    }

    var selectionStroke: Color {
        accent.opacity(colorScheme == .dark ? 0.46 : 0.40)
    }

    var shadow: Color {
        colorScheme == .dark
            ? Color.clear
            : Color.black.opacity(0.14)
    }
}

/// Blends macOS 26 clear and regular native glass layers without lowering foreground opacity.
struct HydrogenWindowGlassBackground: View {
    let appearance: HydrogenGlassAppearance
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                HydrogenGlassPalette(colorScheme: colorScheme).background
            } else {
                HydrogenDesktopBackdrop(blurStrength: appearance.blurStrength)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct HydrogenDesktopBackdrop: NSViewRepresentable {
    var blurStrength: Double

    func makeNSView(context: Context) -> NativeGlassBackdropView {
        let view = NativeGlassBackdropView()
        view.setBlurStrength(blurStrength)
        return view
    }

    func updateNSView(_ view: NativeGlassBackdropView, context: Context) {
        view.setBlurStrength(blurStrength)
    }
}

private final class NativeGlassBackdropView: NSView {
    private let clearMaterial = NSGlassEffectView()
    private let regularMaterial = NSGlassEffectView()

    override init(frame frameRect: NSRect) {
        clearMaterial.style = .clear
        clearMaterial.cornerRadius = 0
        regularMaterial.style = .regular
        regularMaterial.cornerRadius = 0
        super.init(frame: frameRect)
        for view in [clearMaterial, regularMaterial] {
            view.frame = bounds
            view.autoresizingMask = [.width, .height]
            addSubview(view)
        }
    }

    required init?(coder: NSCoder) { nil }

    func setBlurStrength(_ strength: Double) {
        let clamped = AppPreferences.normalizedGlassBlurStrength(strength)
        regularMaterial.alphaValue = clamped
        regularMaterial.isHidden = clamped == 0
        clearMaterial.isHidden = clamped == 1
    }
}

/// Change the material behind the content while keeping text and controls fully opaque.
struct HydrogenGlassBackdrop<S: Shape>: View {
    let shape: S
    let strength: Double
    var interactive = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    var body: some View {
        ZStack {
            if reduceTransparency {
                shape.fill(HydrogenGlassPalette(colorScheme: colorScheme).background)
            } else {
                if strength < 1 {
                    Color.clear.glassEffect(.clear.interactive(interactive), in: shape)
                }
                if strength > 0 {
                    Color.clear.glassEffect(.regular.interactive(interactive), in: shape)
                        .opacity(strength)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// Shared dual-layer glass card material aligned with the window backdrop.
struct HydrogenTileGlassSurface: ViewModifier {
    var radius: CGFloat
    var interactive: Bool
    var isHovering: Bool = false
    @Environment(\.hydrogenGlassAppearance) private var appearance
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenReduceMotion) private var reduceMotion
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityShowBorders) private var showBorders

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let highContrast = contrast == .increased || showBorders
        content
            .background {
                HydrogenGlassBackdrop(shape: shape, strength: appearance.blurStrength,
                                      interactive: interactive && !reduceMotion)
            }
        .overlay {
            let restingStroke = colorScheme == .dark
                ? Color.white.opacity(isHovering ? 0.24 : 0.15)
                : Color.black.opacity(isHovering ? 0.14 : 0.09)
            shape.strokeBorder(
                highContrast
                    ? Color.primary.opacity(0.65)
                    : restingStroke,
                lineWidth: highContrast ? 1.5 : 0.85
            )
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

struct HydrogenGlassCard<Content: View>: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion
    @State private var isHovering = false
    let radius: CGFloat
    let padding: CGFloat
    @ViewBuilder let content: Content

    init(
        radius: CGFloat = 16,
        padding: CGFloat = 0,
        @ViewBuilder content: () -> Content
    ) {
        self.radius = radius
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        let palette = HydrogenGlassPalette(colorScheme: colorScheme, accent: accent)
        content
            .padding(padding)
            .frame(maxWidth: .infinity)
            .modifier(HydrogenTileGlassSurface(radius: radius, interactive: true, isHovering: isHovering))
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .scaleEffect(HydrogenGlassCardMotion.scale(isHovering: isHovering, reduceMotion: reduceMotion))
            .offset(y: HydrogenGlassCardMotion.verticalOffset(isHovering: isHovering, reduceMotion: reduceMotion))
            .brightness(isHovering ? 0.018 : 0)
            .shadow(
                color: palette.shadow.opacity(
                    HydrogenGlassCardMotion.shadowOpacity(isHovering: isHovering, reduceMotion: reduceMotion)
                ),
                radius: 12,
                y: 4
            )
            .onHover { isHovering = $0 }
            .animation(
                reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.74),
                value: isHovering
            )
    }
}

struct HydrogenControlGlass: ViewModifier {
    var radius: CGFloat = 10
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if reduceTransparency {
            content
                .background(HydrogenGlassPalette(colorScheme: colorScheme).cardFill, in: shape)
                .overlay {
                    shape.strokeBorder(Color.primary.opacity(0.28), lineWidth: 1)
                }
        } else {
            content
                .glassEffect(.regular, in: .rect(cornerRadius: radius))
                .overlay {
                    shape.strokeBorder(HydrogenGlassPalette(colorScheme: colorScheme).cardStroke, lineWidth: 0.7)
                        .allowsHitTesting(false)
                }
        }
    }
}

struct HydrogenLiquidGlassButtonStyle: ButtonStyle {
    var radius: CGFloat = 12
    var tint: Color?
    var hoverScale = 1.025
    var pressedScale = 0.975

    func makeBody(configuration: Configuration) -> some View {
        HydrogenLiquidGlassButtonBody(
            label: configuration.label,
            isPressed: configuration.isPressed,
            radius: radius,
            tint: tint,
            hoverScale: hoverScale,
            pressedScale: pressedScale
        )
    }
}

private struct HydrogenLiquidGlassButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let radius: CGFloat
    let tint: Color?
    let hoverScale: Double
    let pressedScale: Double
    @State private var isHovering = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.hydrogenReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            surface
                .scaleEffect(HydrogenControlMotion.scale(
                    isHovering: isHovering && isEnabled,
                    isPressed: isPressed && isEnabled,
                    reduceMotion: reduceMotion,
                    hoverScale: hoverScale,
                    pressedScale: pressedScale
                ))
                .offset(y: isHovering && !isPressed && !reduceMotion && isEnabled ? -1.5 : 0)
                .brightness(isHovering && isEnabled ? 0.025 : 0)
                .shadow(color: .black.opacity(isHovering && !reduceMotion && isEnabled ? 0.12 : 0), radius: 10, y: 5)
        }
        .opacity(isEnabled ? 1 : 0.48)
        .contentShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
        .animation(reduceMotion ? nil : .spring(response: 0.28, dampingFraction: 0.72), value: isHovering)
        .animation(reduceMotion ? nil : .spring(response: 0.20, dampingFraction: 0.68), value: isPressed)
        .onHover { isHovering = $0 }
    }

    @ViewBuilder
    private var surface: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let palette = HydrogenGlassPalette(colorScheme: colorScheme)
        if reduceTransparency {
            label
                .foregroundStyle(palette.primaryText)
                .background(
                    (tint ?? palette.cardFill),
                    in: shape
                )
                .overlay {
                    shape.strokeBorder(Color.primary.opacity(0.28), lineWidth: 1)
                }
        } else {
            label
                .foregroundStyle(palette.primaryText)
                .glassEffect(.regular.tint(tint), in: .rect(cornerRadius: radius))
                .overlay {
                    shape.strokeBorder(
                        palette.cardStroke.opacity(0.75),
                        lineWidth: 0.65
                    )
                    .allowsHitTesting(false)
                }
        }
    }
}

struct HydrogenLiquidActionButton: View {
    let title: LocalizedStringKey
    var symbol: String? = nil
    var tint: Color? = nil
    var compact = false
    let action: () -> Void

    var body: some View {
        let height: CGFloat = compact ? 28 : 34
        Button(action: action) {
            Group {
                if let symbol {
                    Label(title, systemImage: symbol)
                } else {
                    Text(title)
                }
            }
            .font(.system(size: compact ? 11.5 : 13, weight: .bold, design: .rounded))
            .padding(.horizontal, compact ? 11 : 14)
            .frame(height: height)
            .fixedSize(horizontal: true, vertical: false)
        }
        .buttonStyle(HydrogenLiquidGlassButtonStyle(radius: compact ? 10 : 12, tint: tint))
    }
}

struct HydrogenLiquidToggle: View {
    @Binding var isOn: Bool
    var label: LocalizedStringKey
    var tint: Color? = nil
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false
    @State private var isPressing = false
    @State private var isTransitStretching = false
    @State private var dragProgress: CGFloat?
    @State private var stretchTask: Task<Void, Never>?

    private let trackWidth: CGFloat = 50
    private let trackHeight: CGFloat = 28
    private let trackInset: CGFloat = 3
    private let restThumbWidth: CGFloat = 26
    private let restThumbHeight: CGFloat = 22
    private let stretchedThumbWidth: CGFloat = 32
    private let stretchedThumbHeight: CGFloat = 24

    private var effectiveProgress: CGFloat {
        if let dragProgress { return dragProgress }
        return isOn ? 1 : 0
    }

    private var effectiveOn: Bool {
        if let dragProgress { return dragProgress >= 0.5 }
        return isOn
    }

    private var isLiquidExpanded: Bool {
        (isPressing || isTransitStretching) && !reduceMotion && isEnabled
    }

    private var thumbWidth: CGFloat {
        isLiquidExpanded ? stretchedThumbWidth : restThumbWidth
    }

    private var thumbHeight: CGFloat {
        isLiquidExpanded ? stretchedThumbHeight : restThumbHeight
    }

    private var thumbOffsetX: CGFloat {
        let travel = trackWidth - trackInset * 2 - thumbWidth
        return (effectiveProgress - 0.5) * travel
    }

    var body: some View {
        let activeTint = tint ?? accent
        let offTrackFill = colorScheme == .dark
            ? Color.white.opacity(isHovering ? 0.22 : 0.16)
            : Color.black.opacity(isHovering ? 0.15 : 0.11)
        let onTrackFill = activeTint.opacity(colorScheme == .dark ? 0.90 : 0.94)
        let trackHairline = colorScheme == .dark
            ? Color.white.opacity(effectiveOn ? 0.20 : 0.12)
            : Color.black.opacity(effectiveOn ? 0.08 : 0.07)

        ZStack {
            Capsule(style: .continuous)
                .fill(effectiveOn ? onTrackFill : offTrackFill)
                .overlay {
                    if effectiveOn {
                        Capsule(style: .continuous)
                            .fill(
                                LinearGradient(
                                    colors: [.white.opacity(0.22), .clear],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                    }
                }
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(trackHairline, lineWidth: 0.75)
                }
                .frame(width: trackWidth, height: trackHeight)
                .animation(
                    reduceMotion ? .easeOut(duration: 0.10) : .easeInOut(duration: 0.18),
                    value: effectiveOn
                )

            thumbView
                .offset(x: thumbOffsetX)
        }
        .frame(width: trackWidth, height: trackHeight)
        .scaleEffect(
            isPressing && !reduceMotion && isEnabled
                ? 1.03
                : (isHovering && !reduceMotion && isEnabled ? 1.02 : 1)
        )
        .opacity(isEnabled ? 1 : 0.45)
        .frame(width: trackWidth, height: HydrogenControlMotion.minimumHitTarget)
        .contentShape(Rectangle())
        .gesture(toggleGesture)
        .onHover { isHovering = $0 }
        .onDisappear {
            stretchTask?.cancel()
            stretchTask = nil
        }
        .animation(
            reduceMotion ? .easeOut(duration: 0.10) : .spring(response: 0.24, dampingFraction: 0.74),
            value: isHovering
        )
        .animation(
            reduceMotion ? .easeOut(duration: 0.10) : .spring(response: 0.22, dampingFraction: 0.66),
            value: isPressing
        )
        .animation(
            reduceMotion ? .easeOut(duration: 0.10) : .spring(response: 0.24, dampingFraction: 0.68),
            value: isTransitStretching
        )
        .animation(
            reduceMotion ? .easeOut(duration: 0.12) : .spring(response: 0.34, dampingFraction: 0.70),
            value: isOn
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(isOn ? .isSelected : [])
        .accessibilityAction {
            guard isEnabled else { return }
            triggerToggleWithPulse(to: !isOn)
        }
    }

    @ViewBuilder
    private var thumbView: some View {
        let showsGlassLens = isLiquidExpanded && !reduceTransparency
        let shape = Capsule(style: .continuous)

        ZStack {
            shape
                .fill(Color.white)
                .opacity(
                    showsGlassLens
                        ? (colorScheme == .dark ? 0.24 : 0.42)
                        : 1.0
                )

            if !reduceTransparency {
                shape
                    .fill(.clear)
                    .glassEffect(.clear, in: .capsule)
                    .opacity(showsGlassLens ? 1 : 0)
            }

            shape
                .strokeBorder(
                    LinearGradient(
                        colors: showsGlassLens
                            ? [.white.opacity(0.95), .white.opacity(0.28), .white.opacity(0.75)]
                            : [
                                Color.black.opacity(colorScheme == .dark ? 0.10 : 0.05),
                                Color.black.opacity(colorScheme == .dark ? 0.10 : 0.05)
                            ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    ),
                    lineWidth: showsGlassLens ? 1.0 : 0.5
                )
        }
        .frame(width: thumbWidth, height: thumbHeight)
        .shadow(
            color: Color.black.opacity(
                showsGlassLens ? 0.16 : (colorScheme == .dark ? 0.28 : 0.16)
            ),
            radius: showsGlassLens ? 5 : 3,
            y: showsGlassLens ? 2 : 1.2
        )
    }

    private var toggleGesture: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard isEnabled else { return }
                if !isPressing {
                    isPressing = true
                }
                let maxTravel = max(1, trackWidth - trackInset * 2 - restThumbWidth)
                if abs(value.translation.width) >= 3 || dragProgress != nil {
                    let base: CGFloat = isOn ? 1 : 0
                    let raw = base + value.translation.width / maxTravel
                    dragProgress = min(1, max(0, raw))
                }
            }
            .onEnded { value in
                guard isEnabled else { return }
                let dragged = dragProgress
                isPressing = false
                withAnimation(
                    reduceMotion
                        ? .easeOut(duration: 0.10)
                        : .spring(response: 0.32, dampingFraction: 0.70)
                ) {
                    dragProgress = nil
                }

                if let dragged, abs(value.translation.width) >= 4 {
                    let target = dragged >= 0.5
                    if target != isOn {
                        triggerToggleWithPulse(to: target)
                    }
                } else {
                    triggerToggleWithPulse(to: !isOn)
                }
            }
    }

    private func triggerToggleWithPulse(to newValue: Bool) {
        if reduceMotion {
            isOn = newValue
            return
        }
        stretchTask?.cancel()
        isTransitStretching = true
        isOn = newValue
        stretchTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(145))
            guard !Task.isCancelled else { return }
            isTransitStretching = false
        }
    }
}

struct HydrogenPillSegment<Value: Hashable & Identifiable>: View where Value.ID == Value {
    let values: [Value]
    @Binding var selection: Value
    let title: (Value) -> String
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenAccent) private var accent
    @Environment(\.hydrogenReduceMotion) private var reduceMotion
    @Namespace private var selectionNamespace
    @State private var hoveredValue: Value?

    var body: some View {
        let palette = HydrogenGlassPalette(colorScheme: colorScheme, accent: accent)
        HStack(spacing: 4) {
            ForEach(values) { value in
                Button {
                    withAnimation(reduceMotion ? nil : .spring(response: 0.26, dampingFraction: 0.78)) {
                        selection = value
                    }
                } label: {
                    Text(title(value))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundStyle(selection == value ? palette.accent : palette.secondaryText)
                        .frame(height: 26)
                        .padding(.horizontal, 11)
                        .background {
                            if selection == value {
                                Capsule(style: .continuous)
                                    .fill(palette.selectionFill)
                                    .overlay {
                                        Capsule(style: .continuous)
                                            .strokeBorder(palette.selectionStroke, lineWidth: 0.8)
                                    }
                                    .matchedGeometryEffect(id: "segment-selection", in: selectionNamespace)
                            } else if hoveredValue == value {
                                Capsule(style: .continuous)
                                    .fill(palette.selectionHover)
                            }
                        }
                }
                .buttonStyle(.plain)
                .scaleEffect(hoveredValue == value && !reduceMotion ? 1.025 : 1)
                .onHover { hovering in
                    withAnimation(reduceMotion ? nil : .spring(response: 0.24, dampingFraction: 0.76)) {
                        if hovering {
                            hoveredValue = value
                        } else if hoveredValue == value {
                            hoveredValue = nil
                        }
                    }
                }
            }
        }
        .padding(3)
        .background {
            Capsule(style: .continuous)
                .fill(palette.selectionTrack)
                .overlay {
                    Capsule(style: .continuous)
                        .strokeBorder(palette.selectionStroke.opacity(0.48), lineWidth: 0.8)
                }
        }
    }
}

struct HydrogenAccentColorPicker: View {
    let title: LocalizedStringKey
    let selectedLabel: String
    @Binding var selection: HydrogenAccent
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.hydrogenReduceMotion) private var reduceMotion

    var body: some View {
        let palette = HydrogenGlassPalette(colorScheme: colorScheme)
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Text(title)
                    .font(.system(size: 12.5, weight: .bold, design: .rounded))
                Spacer(minLength: 0)
                Text(selection.localizedTitle)
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(palette.secondaryText)
            }

            HStack(spacing: 9) {
                ForEach(HydrogenAccent.allCases) { accent in
                    let isSelected = accent == selection
                    let swatch = accent.color(for: colorScheme)
                    Button {
                        selection = accent
                    } label: {
                        ZStack {
                            Circle()
                                .fill(swatch)
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 10, weight: .heavy))
                                    .foregroundStyle(colorScheme == .dark ? Color.black : Color.white)
                            }
                        }
                        .frame(width: 26, height: 26)
                        .padding(3)
                        .overlay {
                            Circle()
                                .strokeBorder(
                                    isSelected ? palette.primaryText : palette.cardStroke,
                                    lineWidth: isSelected ? 1.8 : 0.8
                                )
                        }
                        .scaleEffect(isSelected ? 1 : 0.94)
                    }
                    .buttonStyle(.plain)
                    .help(accent.localizedTitle)
                    .accessibilityLabel(accent.localizedTitle)
                    .accessibilityValue(isSelected ? selectedLabel : "")
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: isSelected)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
