import Combine
import Foundation

/// JYLY game logic for the watch.
///
/// 20 rounds × 5 putts = 100 total putts across 6 distances.
/// The distance for the next round is decided by the number of hits in the
/// current round: next roundDst = hits + 5 * (1 + dstIndex).
/// Score is distance-weighted: each round adds hits × roundDst.
///
/// dstIndex 0 = normal (5–10m, start at 10m), 1 = long (10–15m, start at 15m).
/// hitsPerDst/puttsPerDst are indexed at roundDst - 4, matching Flutter.
class JylyGame: ObservableObject, GameProtocol {
    let gameName: String
    let maxHits = 5
    let distances: [String]
    let dstIndex: Int
    let rated: Bool

    private let rounds = 20
    private let puttsPerRound = 5

    var statsKey: String { gameName }
    var maxScore: Int { 1000 + 500 * dstIndex }

    /// (roundDst, hits) per completed round, used for undo and the round sheet.
    private(set) var roundHistory: [(roundDst: Int, hits: Int)] = []

    @Published private(set) var gameInit = 0
    @Published private(set) var score = 0
    @Published private(set) var totalHits = 0
    @Published private(set) var percent: Double = 0.0
    @Published private(set) var roundDst: Int
    @Published private(set) var hitsPerRound: [Int]
    @Published private(set) var puttsPerRoundList: [Int]
    @Published private(set) var hitsPerDst: [Int]
    @Published private(set) var puttsPerDst: [Int]

    init(dstIndex: Int, distances: [String], rated: Bool) {
        self.dstIndex = dstIndex
        self.distances = distances
        self.rated = dstIndex == 0 ? rated : true // Long mode is always rated
        self.gameName = dstIndex == 0 ? "jyly" : "jylylong"
        self.roundDst = 10 + dstIndex * 5
        self.hitsPerRound = Array(repeating: 0, count: 20)
        self.puttsPerRoundList = Array(repeating: 5, count: 20)
        self.hitsPerDst = Array(repeating: 0, count: 12)
        self.puttsPerDst = Array(repeating: 0, count: 12)
    }

    /// Index of the current distance in the 6-label distances list.
    var currentDstLabelIndex: Int {
        roundDst - 5 - 5 * dstIndex
    }

    var puttsLeft: Int {
        (rounds - gameInit) * puttsPerRound
    }

    /// Max possible score per round (5 hits from the longest distance).
    private var maxScorePerRound: Int {
        50 + 25 * dstIndex
    }

    var state: GameState {
        GameState(
            gameInit: gameInit,
            finishedInit: rounds,
            score: score,
            hits: totalHits,
            putts: gameInit * puttsPerRound,
            percent: percent,
            hitsPerSequence: hitsPerRound,
            puttsPerSequence: puttsPerRoundList,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst,
            currentDistanceLabel: currentDstLabelIndex >= 0 && currentDstLabelIndex < distances.count
                ? distances[currentDstLabelIndex]
                : "",
            maxHits: maxHits
        )
    }

    func setScore(hits: Int) {
        guard gameInit < rounds else { return }

        score += hits * roundDst
        totalHits += hits
        hitsPerRound[gameInit] = hits
        percent = Double(score) / Double((gameInit + 1) * maxScorePerRound) * 100.0

        roundHistory.append((roundDst: roundDst, hits: hits))
        gameInit += 1

        let thIndex = roundDst - 4
        puttsPerDst[thIndex] += puttsPerRound
        hitsPerDst[thIndex] += hits

        roundDst = hits + 5 * (1 + dstIndex)
    }

    func goBack() {
        guard let last = roundHistory.last else { return }

        score -= last.hits * last.roundDst
        totalHits -= last.hits

        let thIndex = last.roundDst - 4
        puttsPerDst[thIndex] -= puttsPerRound
        hitsPerDst[thIndex] -= last.hits

        gameInit -= 1
        hitsPerRound[gameInit] = 0
        roundDst = last.roundDst
        roundHistory.removeLast()

        percent = gameInit > 0
            ? Double(score) / Double(gameInit * maxScorePerRound) * 100.0
            : 0.0
    }

    func buildResult() -> GameResult {
        GameResult(
            roundId: UUID().uuidString,
            game: gameName,
            dst: "",
            score: score,
            hits: totalHits,
            putts: rounds * puttsPerRound, // 100
            percent: percent,
            hitsPerSequence: hitsPerRound,
            puttsPerSequence: puttsPerRoundList,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst,
            rated: rated
        )
    }
}
