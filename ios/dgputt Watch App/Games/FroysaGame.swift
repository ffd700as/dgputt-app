import Combine
import Foundation

/// Frøysa game logic for the watch.
///
/// Fixed setup: 5 sets × 4 distances × 5 putts = 100 total putts.
/// The distances repeat the pattern [0, 1, 3, 4] from the full distance
/// list (e.g. 4m, 5m, 7m, 8m), starting from the closest.
/// Score is total hits (max 100).
///
/// hitsPerDst/puttsPerDst accumulate at indices 0, 1, 3 and 4, matching the
/// Flutter implementation.
class FroysaGame: ObservableObject, GameProtocol {
    let gameName = "froysa"
    let maxHits = 5
    let distances: [String]
    let statsKey = "froysa"
    let maxScore = 100

    /// Distance indices (into the full list) used per round, repeating.
    static let patternIndices = [0, 1, 3, 4]

    private let rounds = 20
    private let puttsPerRound = 5

    @Published private(set) var gameInit = 0
    @Published private(set) var score = 0
    @Published private(set) var putts = 0
    @Published private(set) var percent: Double = 0.0
    @Published private(set) var hitsPerRound: [Int]
    @Published private(set) var puttsPerRoundList: [Int]
    @Published private(set) var hitsPerDst: [Int]
    @Published private(set) var puttsPerDst: [Int]

    init(distances: [String]) {
        self.distances = distances
        self.hitsPerRound = Array(repeating: 0, count: 20)
        self.puttsPerRoundList = Array(repeating: 0, count: 20)
        self.hitsPerDst = Array(repeating: 0, count: 12)
        self.puttsPerDst = Array(repeating: 0, count: 12)
    }

    /// The full-list distance index for a given round.
    static func dstIndex(forRound round: Int) -> Int {
        patternIndices[round % 4]
    }

    /// The distance label for a given round.
    func label(forRound round: Int) -> String {
        let index = Self.dstIndex(forRound: round)
        return index < distances.count ? distances[index] : "\(index)"
    }

    /// Total hits in a set (0-based), 4 rounds per set.
    func hits(inSet set: Int) -> Int {
        let start = set * 4
        return hitsPerRound[start..<min(start + 4, rounds)].reduce(0, +)
    }

    /// Whether all 4 rounds of a set (0-based) are completed.
    func isSetComplete(_ set: Int) -> Bool {
        gameInit >= (set + 1) * 4
    }

    var currentSet: Int {
        min(gameInit / 4, 4)
    }

    var puttsLeft: Int {
        (rounds - gameInit) * puttsPerRound
    }

    var state: GameState {
        GameState(
            gameInit: gameInit,
            finishedInit: rounds,
            score: score,
            hits: score,
            putts: putts,
            percent: percent,
            hitsPerSequence: hitsPerRound,
            puttsPerSequence: puttsPerRoundList,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst,
            currentDistanceLabel: label(forRound: min(gameInit, rounds - 1)),
            maxHits: maxHits
        )
    }

    func setScore(hits: Int) {
        guard gameInit < rounds else { return }

        score += hits
        putts += puttsPerRound
        percent = putts > 0 ? (Double(score) / Double(putts)) * 100.0 : 0.0

        let dstIndex = Self.dstIndex(forRound: gameInit)
        hitsPerDst[dstIndex] += hits
        puttsPerDst[dstIndex] += puttsPerRound

        hitsPerRound[gameInit] = hits
        puttsPerRoundList[gameInit] = puttsPerRound
        gameInit += 1
    }

    func goBack() {
        guard gameInit > 0 else { return }

        let lastRound = gameInit - 1
        let lastHits = hitsPerRound[lastRound]

        score -= lastHits
        putts -= puttsPerRound
        percent = putts > 0 ? (Double(score) / Double(putts)) * 100.0 : 0.0

        let dstIndex = Self.dstIndex(forRound: lastRound)
        hitsPerDst[dstIndex] -= lastHits
        puttsPerDst[dstIndex] -= puttsPerRound

        hitsPerRound[lastRound] = 0
        puttsPerRoundList[lastRound] = 0
        gameInit -= 1
    }

    func buildResult() -> GameResult {
        GameResult(
            roundId: UUID().uuidString,
            game: gameName,
            dst: "",
            score: score,
            hits: score,
            putts: rounds * puttsPerRound, // 100
            percent: percent,
            hitsPerSequence: hitsPerRound,
            puttsPerSequence: puttsPerRoundList,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst
        )
    }
}
