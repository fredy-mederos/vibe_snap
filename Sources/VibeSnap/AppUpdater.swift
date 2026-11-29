import AppKit
import SnapUI
import UpdateCheck

/// Checks GitHub for a newer Vibe Snap: a few seconds after launch (at most once an hour), once a day while
/// it runs, and when asked (Check for Updates… in the menu). Each check is one request (`ReleaseFeed`); nothing is
/// downloaded until the person chooses to. A newer version shows in the menu as Update Available.
@MainActor
final class AppUpdater {
    static let repository = "fredy-mederos/vibe_snap"
    static let diskImageName = "VibeSnap.dmg"
    static var repositoryURL: URL { URL(string: "https://github.com/\(repository)")! }

    /// The newest release GitHub named at the last check, kept between launches.
    private(set) var latest: Release?
    private(set) var lastChecked: Date?
    private(set) var isChecking = false
    /// Why the last check failed, until one succeeds.
    private(set) var failure: String?
    /// Called whenever any of the above changes.
    var onChange: (() -> Void)?

    /// The newest release, when it's newer than this copy.
    var available: Release? {
        guard let latest, VersionNumber.isValid(BuildInfo.version),
              VersionNumber.isVersion(BuildInfo.version, olderThan: latest.version) else { return nil }
        return latest
    }

    private var feed = ReleaseFeed(repository: repository, diskImage: diskImageName)
    private let defaults = UserDefaults.standard
    /// False while a debug build tries another repository, so that one's releases aren't kept.
    private var keepsState = true
    private var lastAttempt: Date?
    private var schedule: Task<Void, Never>?

    private enum Key {
        static let latest = "updates.latestRelease"
        static let lastChecked = "updates.lastChecked"
        static let lastAttempt = "updates.lastAttempt"
    }

    init() {
        #if DEBUG
        // -UpdateRepository owner/name checks another repository's releases, to try the menu.
        if let repository = UserDefaults.standard.string(forKey: "UpdateRepository") {
            feed.repository = repository
            keepsState = false
            return
        }
        #endif
        latest = defaults.data(forKey: Key.latest).flatMap { try? JSONDecoder().decode(Release.self, from: $0) }
        lastChecked = defaults.object(forKey: Key.lastChecked) as? Date
        lastAttempt = defaults.object(forKey: Key.lastAttempt) as? Date
    }

    /// Starts the automatic checks; call once, at launch.
    func start() {
        guard schedule == nil else { return }
        #if DEBUG
        // Development builds check only when asked; -CheckForUpdates YES (or -UpdateRepository) checks at launch.
        guard UserDefaults.standard.bool(forKey: "CheckForUpdates") || !keepsState else { return }
        #endif
        schedule = Task {
            try? await Task.sleep(for: .seconds(5))
            await checkIfDue(after: 60 * 60)
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60 * 60))
                await checkIfDue(after: 24 * 60 * 60)
            }
        }
    }

    private func checkIfDue(after interval: TimeInterval) async {
        if let last = [lastChecked, lastAttempt].compactMap({ $0 }).max(), Date.now.timeIntervalSince(last) < interval { return }
        await check()
    }

    /// Asks GitHub for the newest release now.
    func check() async {
        guard !isChecking else { return }
        guard VersionNumber.isValid(BuildInfo.version) else {
            failure = L10n.text(.updateNoVersion)
            onChange?()
            return
        }
        isChecking = true
        onChange?()
        defer {
            isChecking = false
            onChange?()
        }
        lastAttempt = .now
        save(lastAttempt, Key.lastAttempt)
        do {
            latest = try await feed.latestRelease()
            lastChecked = .now
            failure = nil
            save(latest.flatMap { try? JSONEncoder().encode($0) }, Key.latest)
            save(lastChecked, Key.lastChecked)
        } catch UpdateCheckError.unexpectedResponse(let status) {
            failure = status == 403 || status == 429
                ? L10n.text(.updateRateLimited) : L10n.text(.updateHTTPError, status)
        } catch {
            failure = error.localizedDescription
        }
    }

    /// Opens the release's disk image (the browser downloads it), or its page when it has none.
    func download(_ release: Release) {
        NSWorkspace.shared.open(release.downloadURL ?? release.pageURL)
    }

    private func save(_ value: Any?, _ key: String) {
        guard keepsState else { return }
        defaults.set(value, forKey: key)
    }
}
