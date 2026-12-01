import Foundation
import Observation

@MainActor
@Observable
final class AnnouncementStore {
    static let shared = AnnouncementStore()

    private(set) var latestAnnouncement: Announcement?
    private(set) var activeAnnouncement: Announcement? {
        didSet {
            if oldValue?.id != activeAnnouncement?.id {
                presentationChanged?(activeAnnouncement)
            }
        }
    }

    @ObservationIgnored var presentationChanged: ((Announcement?) -> Void)?
    private let announcementService: AnnouncementService
    private let announcementDismissalStore: AnnouncementDismissalStore
    private let appVersionProvider: @Sendable () -> String?
    private let nowProvider: @Sendable () -> Date
    @ObservationIgnored private var fetchedAnnouncement: Announcement?
    @ObservationIgnored private var lastSuccessfulAnnouncementFetch: Date?
    @ObservationIgnored private var isFetchingAnnouncement = false
    @ObservationIgnored private var announcementBoundaryTask: Task<Void, Never>?
    private let announcementRefreshCooldown: TimeInterval = 1800

    init(
        announcementService: AnnouncementService = AnnouncementService(),
        appVersionProvider: @escaping @Sendable () -> String? = {
            Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        },
        nowProvider: @escaping @Sendable () -> Date = { Date() },
        userDefaults: UserDefaults = .standard
    ) {
        self.announcementService = announcementService
        self.appVersionProvider = appVersionProvider
        self.nowProvider = nowProvider
        announcementDismissalStore = AnnouncementDismissalStore(userDefaults: userDefaults)
    }

    func checkForAnnouncement(force: Bool = false) async {
        guard !isFetchingAnnouncement else { return }
        let now = nowProvider()
        if !force,
           let lastFetch = lastSuccessfulAnnouncementFetch,
           now.timeIntervalSince(lastFetch) < announcementRefreshCooldown {
            updateAnnouncementPresentation(at: now)
            return
        }
        isFetchingAnnouncement = true
        defer { isFetchingAnnouncement = false }
        do {
            fetchedAnnouncement = try await announcementService.fetchLatestAnnouncement()
            lastSuccessfulAnnouncementFetch = nowProvider()
        } catch {
            // Offline, the last successful response still follows its local display window.
        }
        updateAnnouncementPresentation(at: nowProvider())
    }

    private func updateAnnouncementPresentation(at now: Date) {
        announcementBoundaryTask?.cancel()
        announcementBoundaryTask = nil
        if let item = fetchedAnnouncement, item.isActive(at: now, appVersion: appVersionProvider()) {
            latestAnnouncement = item
            if activeAnnouncement?.id == item.id || announcementDismissalStore.shouldPresent(item, at: now) {
                activeAnnouncement = item
            } else {
                activeAnnouncement = nil
            }
        } else {
            latestAnnouncement = nil
            activeAnnouncement = nil
        }

        let nextBoundary = [fetchedAnnouncement?.startsAt, fetchedAnnouncement?.expiresAt]
            .compactMap { $0 }.filter { $0 > now }.min()
        if let nextBoundary {
            announcementBoundaryTask = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(nextBoundary.timeIntervalSince(now)))
                } catch { return }
                guard let self, !Task.isCancelled else { return }
                self.updateAnnouncementPresentation(at: self.nowProvider())
            }
        }
    }

    deinit {
        announcementBoundaryTask?.cancel()
    }

    func dismissActiveAnnouncement() {
        guard let announcement = activeAnnouncement else { return }
        announcementDismissalStore.markDismissed(announcement, at: nowProvider())
        activeAnnouncement = nil
    }

    func reopenLatestAnnouncement() {
        guard let latest = latestAnnouncement,
              latest.isActive(at: nowProvider(), appVersion: appVersionProvider()) else {
            return
        }
        activeAnnouncement = latest
    }
}
