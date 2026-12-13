import Foundation
import SwiftUI

/// User state synced from the phone: login status, entitlement and the
/// distance lists (already resolved to the user's unit setting).
///
/// Enables starting rounds directly on the watch with the same access rules
/// as in the phone app. Persisted to UserDefaults so it survives app
/// restarts without phone contact.
struct WatchUserState {
    let loggedIn: Bool
    let fullAccess: Bool
    let dstNormal: [String]
    let dstLong: [String]
    let dstFull: [String]
    let tags: [WatchTag]

    init?(dict: [String: Any]) {
        guard let loggedIn = dict["loggedIn"] as? Bool else { return nil }
        self.loggedIn = loggedIn
        self.fullAccess = dict["fullAccess"] as? Bool ?? false
        self.dstNormal = dict["dstNormal"] as? [String] ?? []
        self.dstLong = dict["dstLong"] as? [String] ?? []
        self.dstFull = dict["dstFull"] as? [String] ?? []
        let tagDicts = dict["tags"] as? [[String: Any]] ?? []
        let parsed = tagDicts.compactMap(WatchTag.init(dict:))
        self.tags = parsed.isEmpty ? WatchTag.defaults : parsed
    }
}

/// A round tag (title + grouping category), synced from the phone's tag
/// list. Falls back to the app's default tags until the first sync.
struct WatchTag: Identifiable, Hashable {
    let title: String
    let category: String

    var id: String { title }

    init(title: String, category: String) {
        self.title = title
        self.category = category
    }

    init?(dict: [String: Any]) {
        guard let title = dict["title"] as? String,
              let category = dict["category"] as? String else { return nil }
        self.init(title: title, category: category)
    }

    /// Mirrors TagProvider.defaultTags in the Flutter app.
    static let defaults: [WatchTag] = [
        WatchTag(title: "Indoor", category: "location"),
        WatchTag(title: "Outdoor", category: "location"),
        WatchTag(title: "Marksman", category: "basket"),
        WatchTag(title: "ChampCap", category: "basket"),
        WatchTag(title: "Elevated", category: "basket"),
        WatchTag(title: "Headwind", category: "condition"),
        WatchTag(title: "Tailwind", category: "condition"),
        WatchTag(title: "Wet", category: "condition"),
        WatchTag(title: "Cold", category: "condition"),
        WatchTag(title: "Warm", category: "condition"),
        WatchTag(title: "Uphill", category: "elevation"),
        WatchTag(title: "Downhill", category: "elevation"),
        WatchTag(title: "Straddle", category: "stance"),
        WatchTag(title: "Stagger", category: "stance"),
        WatchTag(title: "Knee", category: "stance"),
        WatchTag(title: "Step", category: "stance"),
        WatchTag(title: "Jump", category: "stance"),
        WatchTag(title: "Spin", category: "style"),
        WatchTag(title: "Push", category: "style"),
        WatchTag(title: "Scuba", category: "style"),
        WatchTag(title: "Turbo", category: "style"),
    ]
}

/// Career stats for the active game, synced from the phone. Used for the
/// avg/PB markers on the progress page.
struct RoundStats {
    /// The statsPerGame key these stats belong to (e.g. "stormputt",
    /// "fifty4", "jyly"). Only shown when it matches the running game.
    let statsKey: String
    /// Career average expressed as an expected final score.
    let avgScore: Double
    /// Personal best final score.
    let pbScore: Int

    init?(dict: [String: Any]) {
        guard let statsKey = dict["statsKey"] as? String else { return nil }
        self.statsKey = statsKey
        self.avgScore = (dict["avgScore"] as? NSNumber)?.doubleValue ?? 0
        self.pbScore = (dict["pbScore"] as? NSNumber)?.intValue ?? 0
    }
}

/// A game that can be started directly from the watch.
///
/// Icons and colors mirror the Flutter app's game list: the closest SF
/// Symbol to each Material icon, and the dark-mode game colors.
struct WatchGameInfo: Identifiable {
    let id: String
    let title: String
    let icon: String
    let color: Color
    let free: Bool

    /// The games with watch support. All currently free; the filter is in
    /// place for when a paid game gets watch support.
    static let all: [WatchGameInfo] = [
        WatchGameInfo(
            id: "stormputt",
            title: "StormPutt",
            icon: "cloud.bolt.rain.fill", // ~ Icons.thunderstorm
            color: DgputtTheme.stormputt,
            free: true
        ),
        WatchGameInfo(
            id: "twenty",
            title: "Twenty",
            icon: "chart.pie", // ~ Icons.data_saver_off
            color: DgputtTheme.twenty,
            free: true
        ),
        WatchGameInfo(
            id: "fifty",
            title: "Fifty",
            icon: "circle.circle", // ~ Icons.donut_large
            color: DgputtTheme.fifty,
            free: true
        ),
        WatchGameInfo(
            id: "jyly",
            title: "JYLY",
            icon: "diamond.fill", // ~ Icons.diamond
            color: DgputtTheme.jyly,
            free: true
        ),
        WatchGameInfo(
            id: "froysa",
            title: "Frøysa",
            icon: "lamp.ceiling.fill", // ~ Icons.light
            color: DgputtTheme.froysa,
            free: true
        ),
        WatchGameInfo(
            id: "hundred",
            title: "Hundred",
            icon: "banknote.fill", // ~ Icons.money
            color: DgputtTheme.hundred,
            free: false // requires full access, like in the app
        ),
    ]

    static func info(for id: String) -> WatchGameInfo? {
        all.first { $0.id == id }
    }

    static func available(for userState: WatchUserState) -> [WatchGameInfo] {
        all.filter { $0.free || userState.fullAccess }
    }
}
