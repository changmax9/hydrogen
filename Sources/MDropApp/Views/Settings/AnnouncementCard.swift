import SwiftUI

enum ReleaseNotes {
    static let current: Announcement? = {
        guard let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
              let url = Bundle.main.url(forResource: "ReleaseNotes-\(version)", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? AnnouncementDecoder.decode(data)
    }()
}

struct AnnouncementCard: View {
    let announcement: Announcement
    let language: AppLanguage
    let accent: Color
    let dismiss: () -> Void
    @Environment(\.openURL) private var openURL
    @FocusState private var cardFocused: Bool

    private var kindLabel: String {
        switch announcement.kind {
        case .notice: "Notice"
        case .update: "Update"
        case .warning: "Warning"
        case .maintenance: "Maintenance"
        }
    }

    var body: some View {
        let content = announcement.resolvedContent(for: language)
        let tint = announcement.kind == .warning ? Color.orange : accent
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label(content.badge ?? AppLocalization.string(kindLabel, locale: language.locale),
                      systemImage: announcement.kind.symbol)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(tint)
                    .lineLimit(2)
                Spacer()
                if let date = announcement.publishedAt {
                    Text(date, format: .dateTime.year().month().day().locale(language.locale))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(verbatim: content.title)
                        .font(.system(size: 21, weight: .bold, design: .rounded))
                        .accessibilityAddTraits(.isHeader)
                    Text(verbatim: content.body)
                        .font(.system(size: 14, design: .rounded))
                        .lineSpacing(5)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            }
            .scrollBounceBehavior(.basedOnSize)
            Divider()
            HStack {
                if let url = announcement.validatedActionURL {
                    let title = content.actionTitle ?? AppLocalization.string("Learn more", locale: language.locale)
                    Button { openURL(url) } label: {
                        Label(title, systemImage: "arrow.up.right.square")
                            .lineLimit(2).padding(.horizontal, 10).padding(.vertical, 7)
                    }
                    .buttonStyle(HydrogenLiquidGlassButtonStyle())
                    .help(title)
                }
                Spacer()
                HydrogenLiquidActionButton(title: "Close", symbol: "checkmark", tint: tint.opacity(0.24), action: dismiss)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(22)
        .frame(maxWidth: 520, maxHeight: 380)
        .background(.regularMaterial, in: .rect(cornerRadius: 16))
        .modifier(HydrogenTileGlassSurface(radius: 16, interactive: false))
        .focusable(true, interactions: .edit)
        .focusEffectDisabled()
        .focused($cardFocused)
        .onKeyPress(.escape) { dismiss(); return .handled }
        .onExitCommand(perform: dismiss)
        .task { cardFocused = true }
    }
}
