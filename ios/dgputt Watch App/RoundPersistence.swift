import Foundation

/// Persists the active round to UserDefaults so it survives the app being
/// suspended or killed mid-round.
///
/// Only the original game config and the ordered list of hits per round are
/// stored; the full game state is reproduced by replaying setScore, which is
/// deterministic for all games.
enum RoundPersistence {
    private static let key = "activeRoundState"

    /// Saved rounds older than this are considered abandoned.
    private static let maxAge: TimeInterval = 3 * 60 * 60

    static func save(config: [String: Any], hits: [Int], tags: [String]) {
        let payload: [String: Any] = [
            "config": config,
            "hits": hits,
            "tags": tags,
            "savedAt": Date().timeIntervalSince1970,
        ]
        UserDefaults.standard.set(payload, forKey: key)
    }

    static func load() -> (config: [String: Any], hits: [Int], tags: [String])? {
        guard let payload = UserDefaults.standard.dictionary(forKey: key),
              let config = payload["config"] as? [String: Any],
              let hits = payload["hits"] as? [Int],
              let savedAt = payload["savedAt"] as? TimeInterval,
              Date().timeIntervalSince1970 - savedAt < maxAge
        else {
            return nil
        }
        let tags = payload["tags"] as? [String] ?? []
        return (config, hits, tags)
    }

    static func clear() {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
