import AppKit
import SwiftUI

struct AboutSettingsView: View {
    let accent: Color
    let showReleaseNotes: (Announcement) -> Void
    @State private var announcements = AnnouncementStore.shared
    @State private var updateService = UpdateService.shared

    var body: some View {
        SettingsPage(
            "About",
            subtitle: "Version information and software updates."
        ) {
            SettingsGroup("Hydrogen", symbol: "info.circle") {
                appIdentityRow

                SettingsCardDivider()

                SettingsValueRow(title: "Version", value: shortVersion)

                SettingsCardDivider()

                SettingsValueRow(title: "Build", value: buildNumber)
            }

            SettingsGroup("Announcements", symbol: "megaphone") {
                if let current = announcements.latestAnnouncement {
                    Button { announcements.reopenLatestAnnouncement() } label: {
                        HStack {
                            Text(verbatim: current.resolvedContent(for: AppLocalization.selectedLanguage).title)
                                .lineLimit(2)
                            Spacer()
                            Image(systemName: "chevron.right")
                        }.padding(12)
                    }
                    .buttonStyle(HydrogenLiquidGlassButtonStyle())
                } else {
                    Text("No current announcement")
                        .foregroundStyle(.secondary)
                        .padding()
                }
            }

            SettingsGroup("Release notes", symbol: "text.document") {
                if let notes = ReleaseNotes.current {
                    HydrogenLiquidActionButton(title: "Read release notes", symbol: "doc.text", compact: true) {
                        showReleaseNotes(notes)
                    }.padding()
                }
            }

            SettingsGroup("Disclaimer", symbol: "exclamationmark.shield") {
                SettingsLegalNotice(
                    title: "Independent Project",
                    text: "Hydrogen is an independent project and is not affiliated with, endorsed by, sponsored by, or officially associated with any company, organization, product, or service."
                )

                SettingsCardDivider()

                SettingsLegalNotice(
                    title: "Learning & Knowledge Exchange Only",
                    text: "Hydrogen is provided solely for learning, research, and knowledge-sharing purposes."
                )

                SettingsCardDivider()

                SettingsLegalNotice(
                    title: "Use at Your Own Risk",
                    text: "Hydrogen is provided “as is.” You use it at your own risk. To the fullest extent permitted by law, the developer and contributors are not liable for data loss, file damage, indirect loss, disputes, or other consequences arising from its use."
                )
            }
        }
        .task { await announcements.checkForAnnouncement() }
        .onAppear {
            updateService.refresh()
        }
    }

    private var appIdentityRow: some View {
        HStack(spacing: 14) {
            appIcon

            VStack(alignment: .leading, spacing: 2) {
                Text("Hydrogen")
                    .font(.system(size: 14, weight: .bold, design: .rounded))
                Text(verbatim: "\(shortVersion) (\(buildNumber))")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 12)

            HydrogenLiquidActionButton(
                title: "Check for Updates…",
                symbol: "arrow.triangle.2.circlepath",
                tint: accent.opacity(0.24),
                compact: true
            ) {
                updateService.checkForUpdates()
            }
            .disabled(!updateService.canCheckForUpdates)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
    }

    @ViewBuilder
    private var appIcon: some View {
        if let image = BrandAssets.applicationIcon() {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(width: 44, height: 44)
        } else {
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: 28, weight: .medium))
                .symbolRenderingMode(.hierarchical)
                .frame(width: 44, height: 44)
        }
    }

    private var shortVersion: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "—"
    }

    private var buildNumber: String {
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleVersion"
        ) as? String ?? "—"
    }
}
