import AppKit
import SwiftUI

struct SettingsView: View {
    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityShowBorders) private var showBorders
    @Environment(\.appearsActive) private var appearsActive

    @State private var announcements = AnnouncementStore.shared
    @State private var releaseNotes: Announcement?
    @State private var selection: SettingsSection = .shelfActivation
    @State private var hoveredSection: SettingsSection?
    @State private var languageController = AppLanguageController.shared
    @State private var launchAtLogin = LaunchAtLoginSettings()

    @AppStorage(AppPreferences.shakeEnabledKey)
    private var shakeEnabled = true
    @AppStorage(AppPreferences.shakeSensitivityKey)
    private var shakeSensitivity = 0.5
    @AppStorage(AppPreferences.menuBarDropEnabledKey)
    private var menuBarDropEnabled = true
    @AppStorage(AppPreferences.notchDropEnabledKey)
    private var notchDropEnabled = true
    @AppStorage(AppPreferences.activateNewShelvesKey)
    private var activateNewShelves = false
    @AppStorage(AppPreferences.alwaysCopyDraggedItemsKey)
    private var alwaysCopyDraggedItems = false
    @AppStorage(AppPreferences.reduceMotionKey)
    private var reduceShelfMotion = false
    @AppStorage(AppPreferences.glassBlurStrengthKey)
    private var glassBlurStrength = AppPreferences.defaultGlassBlurStrength
    @AppStorage(AppPreferences.appearanceModeKey)
    private var appearanceModeRaw = HydrogenAppearance.system.rawValue
    @AppStorage(AppPreferences.accentColorKey)
    private var accentColorRaw = HydrogenAccent.hydrogen.rawValue
    @AppStorage(AppPreferences.instantActionSlot1Key)
    private var instantActionSlot1 =
        AppPreferences.defaultInstantActionIDs[0].rawValue
    @AppStorage(AppPreferences.instantActionSlot2Key)
    private var instantActionSlot2 =
        AppPreferences.defaultInstantActionIDs[1].rawValue
    @AppStorage(AppPreferences.instantActionSlot3Key)
    private var instantActionSlot3 =
        AppPreferences.defaultInstantActionIDs[2].rawValue
    @AppStorage(AppPreferences.instantActionSlot4Key)
    private var instantActionSlot4 =
        AppPreferences.defaultInstantActionIDs[3].rawValue

    private var appearanceMode: HydrogenAppearance {
        HydrogenAppearance(rawValue: appearanceModeRaw) ?? .system
    }

    private var accentChoice: HydrogenAccent {
        HydrogenAccent(rawValue: accentColorRaw) ?? .hydrogen
    }

    private var resolvedColorScheme: ColorScheme {
        appearanceMode.preferredColorScheme ?? systemColorScheme
    }

    private var reduceMotion: Bool {
        reduceShelfMotion
            || systemReduceMotion
            || NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    private var glassAppearance: HydrogenGlassAppearance {
        HydrogenGlassAppearance(blurStrength: glassBlurStrength)
    }

    var body: some View {
        let accent = accentChoice.color(for: resolvedColorScheme)
        let palette = HydrogenGlassPalette(colorScheme: resolvedColorScheme, accent: accent)

        HStack(spacing: 0) {
            navigationRail(palette: palette, accent: accent)
                .frame(width: SettingsLayout.sidebarIdealWidth)

            ZStack(alignment: .topLeading) {
                settingsDetail(for: selection, accent: accent)
                    .id(selection)
                    .transition(
                        reduceMotion
                            ? .opacity
                            : .opacity.combined(with: .offset(y: 8))
                    )
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            .animation(
                reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.88),
                value: selection
            )
        }
        .disabled(displayedNotice != nil)
        .allowsHitTesting(displayedNotice == nil)
        .accessibilityHidden(displayedNotice != nil)
        .overlay {
            if let notice = displayedNotice {
                ZStack {
                    Color.black.opacity(0.20).ignoresSafeArea()
                    AnnouncementCard(announcement: notice, language: languageController.selection, accent: accent) {
                        if announcements.activeAnnouncement != nil {
                            announcements.dismissActiveAnnouncement()
                        } else {
                            releaseNotes = nil
                        }
                    }
                    .id(notice.id)
                    .accessibilityAddTraits(.isModal)
                    .padding(24)
                }
                .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96)).combined(with: .offset(y: 8)))
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.12) : displayedNotice == nil
            ? .easeOut(duration: 0.16) : .spring(duration: 0.32, bounce: 0), value: displayedNotice?.id)
        .background {
            HydrogenWindowGlassBackground(appearance: glassAppearance)
                .ignoresSafeArea()
        }
        .foregroundStyle(palette.primaryText)
        .tint(accent)
        .accentColor(accent)
        .preferredColorScheme(appearanceMode.preferredColorScheme)
        .containerBackground(.clear, for: .window)
        .environment(\.hydrogenGlassAppearance, glassAppearance)
        .environment(\.hydrogenReduceMotion, reduceMotion)
        .environment(\.hydrogenAccent, accent)
        .frame(
            minWidth: SettingsLayout.minimumWidth,
            idealWidth: SettingsLayout.preferredWidth,
            maxWidth: .infinity,
            minHeight: SettingsLayout.minimumHeight,
            idealHeight: SettingsLayout.preferredHeight,
            maxHeight: .infinity
        )
        .alert(
            "Hydrogen",
            isPresented: Binding(
                get: { launchAtLogin.errorMessage != nil },
                set: {
                    if !$0 {
                        launchAtLogin.errorMessage = nil
                    }
                }
            )
        ) {
            Button("OK") {
                launchAtLogin.errorMessage = nil
            }
        } message: {
            Text(launchAtLogin.errorMessage ?? "")
        }
        .onAppear {
            launchAtLogin.refresh()
        }
        .environment(languageController)
        .environment(\.locale, languageController.locale)
    }

    private var displayedNotice: Announcement? {
        announcements.activeAnnouncement ?? releaseNotes
    }

    private func navigationRail(
        palette: HydrogenGlassPalette,
        accent: Color
    ) -> some View {
        let sections = SettingsSection.allCases
        let selectedIndex = sections.firstIndex(of: selection) ?? 0
        let itemHeight: CGFloat = 40
        let itemSpacing: CGFloat = 4

        return VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: itemSpacing) {
                ForEach(sections) { section in
                    let isSelected = selection == section
                    let isHovered = hoveredSection == section
                    Button {
                        selection = section
                    } label: {
                        HStack(spacing: 11) {
                            Image(systemName: section.symbol)
                                .font(.system(size: 14, weight: .bold))
                                .frame(width: 20, alignment: .center)
                                .foregroundStyle(
                                    isSelected
                                        ? (appearsActive ? accent : palette.primaryText)
                                        : (isHovered ? palette.primaryText : palette.secondaryText)
                                )
                            Text(section.title)
                                .font(.system(size: 13, weight: isSelected ? .bold : .semibold, design: .rounded))
                                .foregroundStyle(
                                    isSelected ? palette.primaryText : palette.secondaryText
                                )
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                                .layoutPriority(1)
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 13)
                        .frame(maxWidth: .infinity)
                        .frame(height: itemHeight)
                        .background {
                            if !isSelected && isHovered {
                                Capsule(style: .continuous)
                                    .fill(palette.selectionHover)
                            }
                        }
                        .contentShape(Capsule(style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
                            if hovering {
                                hoveredSection = section
                            } else if hoveredSection == section {
                                hoveredSection = nil
                            }
                        }
                    }
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
            .background(alignment: .top) {
                railSelectionCapsule(palette: palette, accent: accent)
                    .frame(height: itemHeight)
                    .offset(y: CGFloat(selectedIndex) * (itemHeight + itemSpacing))
                    .animation(
                        reduceMotion ? nil : .spring(response: 0.30, dampingFraction: 0.78),
                        value: selection
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.top, 46)

            Spacer(minLength: 16)

            SettingsAppIdentityView()
                .padding(.horizontal, 14)
                .padding(.bottom, 16)
        }
    }

    @ViewBuilder
    private func railSelectionCapsule(
        palette: HydrogenGlassPalette,
        accent: Color
    ) -> some View {
        Capsule(style: .continuous)
            .fill(palette.railSelection.opacity(appearsActive ? 1 : 0.45))
            .background {
                if !reduceTransparency {
                    Capsule(style: .continuous)
                        .fill(.clear)
                        .glassEffect(
                            .regular.tint(accent.opacity(0.22)).interactive(!reduceMotion),
                            in: .capsule
                        )
                }
            }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(
                        palette.selectionStroke.opacity(showBorders ? 0.80 : 0.52),
                        lineWidth: showBorders ? 1.5 : 0.8
                    )
            }
            .shadow(
                color: palette.shadow.opacity(0.08),
                radius: 8,
                y: 3
            )
    }

    @ViewBuilder
    private func settingsDetail(
        for section: SettingsSection,
        accent: Color
    ) -> some View {
        switch section {
        case .shelfActivation:
            ShelfActivationSettingsView(
                shakeEnabled: $shakeEnabled,
                shakeSensitivity: $shakeSensitivity,
                menuBarDropEnabled: $menuBarDropEnabled,
                notchDropEnabled: $notchDropEnabled
            )
        case .shelfInteraction:
            ShelfInteractionSettingsView(
                activateNewShelves: $activateNewShelves,
                alwaysCopyDraggedItems: $alwaysCopyDraggedItems,
                reduceShelfMotion: $reduceShelfMotion,
                instantActionSlot1: $instantActionSlot1,
                instantActionSlot2: $instantActionSlot2,
                instantActionSlot3: $instantActionSlot3,
                instantActionSlot4: $instantActionSlot4,
                accent: accent
            )
        case .general:
            GeneralSettingsView(
                languageController: languageController,
                launchAtLogin: launchAtLogin,
                glassBlurStrength: $glassBlurStrength,
                appearanceMode: Binding(
                    get: { appearanceMode },
                    set: { appearanceModeRaw = $0.rawValue }
                ),
                accentChoice: Binding(
                    get: { accentChoice },
                    set: { accentColorRaw = $0.rawValue }
                ),
                accent: accent
            )
        case .about:
            AboutSettingsView(accent: accent, showReleaseNotes: { releaseNotes = $0 })
        }
    }
}
