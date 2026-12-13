import Combine
import Foundation

/// Shared logic for the fixed-distance games (Fifty and Twenty):
/// N rounds × 5 putts from a single chosen distance.
///
/// - Fifty: 10 rounds = 50 putts, result name "Fifty" (capital F, matching
///   Flutter's finishRound call)
/// - Twenty: 4 rounds = 20 putts, result name "twenty"
///
/// hitsPerDst/puttsPerDst accumulate cumulatively at the chosen dstIndex.
/// All other indices remain 0, matching the Flutter implementation.
class FixedDistanceGame: ObservableObject, GameProtocol {
    let gameName: String
    let maxHits = 5
    let distances: [String]
    let statsKey: String
    let maxScore: Int

    private let rounds: Int
    private let puttsPerRound = 5
    private let dstIndex: Int
    let dstLabel: String

    @Published private(set) var gameInit = 0
    @Published private(set) var score = 0
    @Published private(set) var putts = 0
    @Published private(set) var percent: Double = 0.0
    @Published private(set) var hitsPerRound: [Int]
    @Published private(set) var puttsPerRoundList: [Int]
    @Published private(set) var hitsPerDst: [Int]
    @Published private(set) var puttsPerDst: [Int]

    init(
        resultName: String,
        statsPrefix: String,
        rounds: Int,
        dstIndex: Int,
        dstLabel: String,
        distances: [String]
    ) {
        self.gameName = resultName
        self.statsKey = "\(statsPrefix)\(dstIndex)"
        self.maxScore = rounds * puttsPerRound
        self.rounds = rounds
        self.dstIndex = dstIndex
        self.dstLabel = dstLabel
        self.distances = distances
        self.hitsPerRound = Array(repeating: 0, count: rounds)
        self.puttsPerRoundList = Array(repeating: 5, count: rounds)
        self.hitsPerDst = Array(repeating: 0, count: 12)
        self.puttsPerDst = Array(repeating: 0, count: 12)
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
            currentDistanceLabel: dstLabel,
            maxHits: maxHits
        )
    }

    func setScore(hits: Int) {
        guard gameInit < rounds else { return }

        hitsPerRound[gameInit] = hits
        putts += puttsPerRound
        score = hitsPerRound.reduce(0, +)
        percent = putts > 0 ? (Double(score) / Double(putts)) * 100.0 : 0.0

        // Cumulative at chosen distance index
        hitsPerDst[dstIndex] = score
        puttsPerDst[dstIndex] = putts

        gameInit += 1
    }

    func goBack() {
        if gameInit <= 1 {
            gameInit = 0
            score = 0
            putts = 0
            percent = 0.0
            hitsPerRound[0] = 0
            hitsPerDst[dstIndex] = 0
            puttsPerDst[dstIndex] = 0
        } else {
            gameInit -= 1
            score = score - hitsPerRound[gameInit]
            putts = putts - puttsPerRound
            percent = putts > 0 ? (Double(score) / Double(putts)) * 100.0 : 0.0
            hitsPerRound[gameInit] = 0
            hitsPerDst[dstIndex] = score
            puttsPerDst[dstIndex] = putts
        }
    }

    func buildResult() -> GameResult {
        GameResult(
            roundId: UUID().uuidString,
            game: gameName,
            dst: "\(dstIndex)",
            score: score,
            hits: score,
            putts: rounds * puttsPerRound,
            percent: percent,
            hitsPerSequence: hitsPerRound,
            puttsPerSequence: puttsPerRoundList,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst
        )
    }
}
