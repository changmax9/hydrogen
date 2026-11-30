import Foundation
import MDropCore
import SwiftUI

enum HydrogenAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    var id: Self { self }

    var titleKey: LocalizedStringKey {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    var localizedTitle: String {
        switch self {
        case .system: AppLocalization.string("System")
        case .light: AppLocalization.string("Light")
        case .dark: AppLocalization.string("Dark")
        }
    }

    var preferredColorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum HydrogenAccent: String, CaseIterable, Identifiable, Sendable {
    case hydrogen
    case mint
    case cobalt
    case iris
    case terracotta
    case slate
    case graphite

    var id: Self { self }

    var localizedTitle: String {
        switch self {
        case .hydrogen: AppLocalization.string("Hydrogen")
        case .mint: AppLocalization.string("Mint")
        case .cobalt: AppLocalization.string("Cobalt")
        case .iris: AppLocalization.string("Iris")
        case .terracotta: AppLocalization.string("Terracotta")
        case .slate: AppLocalization.string("Slate")
        case .graphite: AppLocalization.string("Graphite")
        }
    }

    func color(for colorScheme: ColorScheme) -> Color {
        switch (self, colorScheme) {
        case (.hydrogen, .dark): Color(red: 0.40, green: 0.78, blue: 0.99)
        case (.hydrogen, _): Color(red: 0.11, green: 0.48, blue: 0.78)
        case (.mint, .dark): Color(red: 0.39, green: 0.87, blue: 0.74)
        case (.mint, _): Color(red: 0.10, green: 0.54, blue: 0.44)
        case (.cobalt, .dark): Color(red: 0.44, green: 0.58, blue: 0.94)
        case (.cobalt, _): Color(red: 0.22, green: 0.36, blue: 0.74)
        case (.iris, .dark): Color(red: 0.61, green: 0.51, blue: 0.90)
        case (.iris, _): Color(red: 0.38, green: 0.30, blue: 0.68)
        case (.terracotta, .dark): Color(red: 0.84, green: 0.52, blue: 0.41)
        case (.terracotta, _): Color(red: 0.64, green: 0.34, blue: 0.26)
        case (.slate, .dark): Color(red: 0.58, green: 0.65, blue: 0.74)
        case (.slate, _): Color(red: 0.32, green: 0.39, blue: 0.49)
        case (.graphite, .dark): Color.white.opacity(0.76)
        case (.graphite, _): Color.black.opacity(0.64)
        }
    }
}

enum AppPreferences {
    static let shakeEnabledKey = "shakeEnabled"
    static let shakeSensitivityKey = "shakeSensitivity"
    static let menuBarDropEnabledKey = "menuBarDropEnabled"
    static let notchDropEnabledKey = "notchDropEnabled"
    static let activateNewShelvesKey = "activateNewShelves"
    static let alwaysCopyDraggedItemsKey = "alwaysCopyDraggedItems"
    static let reduceMotionKey = "reduceShelfMotion"
    static let glassBlurStrengthKey = "glassBlurStrength"
    static let appearanceModeKey = "appearanceMode"
    static let accentColorKey = "accentColor"
    static let instantActionSlot1Key = "instantActionSlot1"
    static let instantActionSlot2Key = "instantActionSlot2"
    static let instantActionSlot3Key = "instantActionSlot3"
    static let instantActionSlot4Key = "instantActionSlot4"

    static let defaultGlassBlurStrength = 1.0

    static let instantActionSlotKeys = [
        instantActionSlot1Key,
        instantActionSlot2Key,
        instantActionSlot3Key,
        instantActionSlot4Key
    ]

    static let defaultInstantActionIDs: [BuiltinActionID] = [
        .systemShare,
        .copyTo,
        .moveTo,
        .createArchive
    ]

    static func shakeEnabled(
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.object(forKey: shakeEnabledKey) as? Bool ?? true
    }

    static func shakeSensitivity(
        in defaults: UserDefaults = .standard
    ) -> Double {
        let value = defaults.object(forKey: shakeSensitivityKey)
            as? Double ?? 0.5
        return min(max(value, 0), 1)
    }

    static func shakeMinimumSegmentDistance(
        in defaults: UserDefaults = .standard
    ) -> Double {
        30 - shakeSensitivity(in: defaults) * 18
    }

    static func menuBarDropEnabled(
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.object(forKey: menuBarDropEnabledKey) as? Bool ?? true
    }

    static func notchDropEnabled(
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.object(forKey: notchDropEnabledKey) as? Bool ?? true
    }

    static func activateNewShelves(
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: activateNewShelvesKey)
    }

    static func alwaysCopyDraggedItems(
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: alwaysCopyDraggedItemsKey)
    }

    static func reduceMotion(
        in defaults: UserDefaults = .standard
    ) -> Bool {
        defaults.bool(forKey: reduceMotionKey)
    }

    static func glassBlurStrength(
        in defaults: UserDefaults = .standard
    ) -> Double {
        let value = defaults.object(forKey: glassBlurStrengthKey)
            as? Double ?? defaultGlassBlurStrength
        return normalizedGlassBlurStrength(value)
    }

    static func normalizedGlassBlurStrength(_ value: Double) -> Double {
        value.isFinite ? min(1, max(0, value)) : 0
    }

    static func appearanceMode(
        in defaults: UserDefaults = .standard
    ) -> HydrogenAppearance {
        defaults.string(forKey: appearanceModeKey)
            .flatMap(HydrogenAppearance.init(rawValue:))
            ?? .system
    }

    static func accentColor(
        in defaults: UserDefaults = .standard
    ) -> HydrogenAccent {
        defaults.string(forKey: accentColorKey)
            .flatMap(HydrogenAccent.init(rawValue:))
            ?? .hydrogen
    }

    static func instantActionIDs(
        in defaults: UserDefaults = .standard
    ) -> [BuiltinActionID] {
        instantActionIDs(
            rawValues: instantActionSlotKeys.map {
                defaults.string(forKey: $0)
            }
        )
    }

    static func instantActionIDs(
        rawValues: [String?]
    ) -> [BuiltinActionID] {
        defaultInstantActionIDs.indices.map { index in
            guard rawValues.indices.contains(index),
                  let rawValue = rawValues[index],
                  let action = BuiltinActionID(rawValue: rawValue)
            else {
                return defaultInstantActionIDs[index]
            }
            return action
        }
    }
}
