import Foundation
import WidgetKit

/// Writes the last completed round to the shared app group so the Smart
/// Stack widget can show it, and pokes WidgetKit to refresh.
enum SharedRoundStore {
    private static let appGroup = "group.com.erlendjohnsen.dgputt.watch"
    private static let lastRoundKey = "lastRound"

    static func saveLastRound(_ result: GameResult, title: String) {
        guard let defaults = UserDefaults(suiteName: appGroup) else { return }
        defaults.set(
            [
                "game": title,
                "score": result.score,
                "putts": result.putts,
                "percent": result.percent,
                "savedAt": Date().timeIntervalSince1970,
            ] as [String: Any],
            forKey: lastRoundKey
        )
        WidgetCenter.shared.reloadAllTimelines()
    }
}
