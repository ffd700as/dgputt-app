import Foundation

/// Represents the current state of a game in progress.
struct GameState {
    let gameInit: Int
    let finishedInit: Int
    let score: Int
    let hits: Int
    let putts: Int
    let percent: Double
    let hitsPerSequence: [Int]
    let puttsPerSequence: [Int]
    let hitsPerDst: [Int]
    let puttsPerDst: [Int]
    let currentDistanceLabel: String
    let maxHits: Int

    var isFinished: Bool {
        gameInit >= finishedInit
    }
}

/// Result payload sent to the phone when a round is completed.
struct GameResult {
    let roundId: String
    let game: String
    let dst: String
    let score: Int
    let hits: Int
    let putts: Int
    let percent: Double
    let hitsPerSequence: [Int]
    let puttsPerSequence: [Int]
    let hitsPerDst: [Int]
    let puttsPerDst: [Int]

    /// Whether the round counts toward ratings (JYLY only).
    var rated: Bool? = nil

    /// Tags attached to the round (e.g. "Incomplete" for Hundred rounds
    /// finished early).
    var chosenTags: [String]? = nil

    /// Convert to dictionary for WatchConnectivity transfer.
    func toDictionary() -> [String: Any] {
        var dict: [String: Any] = [
            "roundId": roundId,
            "game": game,
            "dst": dst,
            "score": score,
            "hits": hits,
            "putts": putts,
            "percent": percent,
            "hitsPerSequence": hitsPerSequence,
            "puttsPerSequence": puttsPerSequence,
            "hitsPerDst": hitsPerDst,
            "puttsPerDst": puttsPerDst,
        ]
        if let rated {
            dict["rated"] = rated
        }
        if let chosenTags {
            dict["chosenTags"] = chosenTags
        }
        return dict
    }
}

/// Protocol that all watch game implementations must conform to.
protocol GameProtocol: ObservableObject {
    /// The game identifier string (e.g. "stormputt", "Fifty", "jyly").
    var gameName: String { get }

    /// Maximum hits per station/round (e.g. 6 for StormPutt, 5 for Fifty/JYLY).
    var maxHits: Int { get }

    /// Distance labels for display on the watch.
    var distances: [String] { get }

    /// The statsPerGame key used for career stats (e.g. "stormputt",
    /// "fifty4", "jyly"). Matches the phone app's game keys.
    var statsKey: String { get }

    /// The maximum possible final score (36, 50, 1000/1500).
    var maxScore: Int { get }

    /// Current game state.
    var state: GameState { get }

    /// Record a score for the current station/round.
    func setScore(hits: Int)

    /// Undo the last score entry.
    func goBack()

    /// Generate the final result for sending to the phone.
    func buildResult() -> GameResult
}
