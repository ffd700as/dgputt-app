import Combine
import Foundation

/// Hundred game logic for the watch.
///
/// Open-ended: putt from a single chosen distance until reaching 100 hits.
/// 5 putts per round; once past 95 hits, one putt at a time (score buttons
/// become 0/1). The saved score is the number of putts used - lower is
/// better.
///
/// The player can finish early; the round is then saved with the
/// "Incomplete" tag, matching the phone app. Undoing while finished early
/// first cancels the early finish.
class HundredGame: ObservableObject, GameProtocol {
    let gameName = "Hundred"
    let distances: [String]
    let dstIndex: Int
    let dstLabel: String

    var statsKey: String { "hundred\(dstIndex)" }
    let maxScore = 100

    /// Buttons switch to 0/1 when only single putts remain.
    var maxHits: Int { score > 95 ? 1 : 5 }

    @Published private(set) var gameInit = 0
    /// Total hits (the target is 100).
    @Published private(set) var score = 0
    @Published private(set) var putts = 0
    @Published private(set) var percent: Double = 0.0
    @Published private(set) var finishedEarly = false
    @Published private(set) var hitsPerRound: [Int] = []
    @Published private(set) var puttsPerRoundList: [Int] = []
    @Published private(set) var hitsPerDst: [Int]
    @Published private(set) var puttsPerDst: [Int]

    init(dstIndex: Int, dstLabel: String, distances: [String]) {
        self.dstIndex = dstIndex
        self.dstLabel = dstLabel
        self.distances = distances
        self.hitsPerDst = Array(repeating: 0, count: 12)
        self.puttsPerDst = Array(repeating: 0, count: 12)
    }

    private var isDone: Bool {
        score >= 100 || finishedEarly
    }

    var state: GameState {
        GameState(
            gameInit: gameInit,
            // Open-ended: only "finished" at 100 hits or after finishing early
            finishedInit: isDone ? gameInit : gameInit + 1,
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
        guard !isDone else { return }

        let roundPutts = score > 95 ? 1 : 5
        putts += roundPutts
        puttsPerRoundList.append(roundPutts)

        score += hits
        hitsPerRound.append(hits)
        percent = putts > 0 ? (Double(score) / Double(putts)) * 100.0 : 0.0

        hitsPerDst[dstIndex] = score
        puttsPerDst[dstIndex] = putts
        gameInit += 1
    }

    func goBack() {
        // Undo while finished early cancels the early finish first
        if finishedEarly {
            finishedEarly = false
            return
        }
        guard gameInit > 0 else { return }

        putts -= puttsPerRoundList.removeLast()
        score -= hitsPerRound.removeLast()
        percent = putts > 0 ? (Double(score) / Double(putts)) * 100.0 : 0.0

        hitsPerDst[dstIndex] = score
        puttsPerDst[dstIndex] = putts
        gameInit -= 1
    }

    func finishEarly() {
        guard !isDone, gameInit > 0 else { return }
        finishedEarly = true
    }

    func buildResult() -> GameResult {
        GameResult(
            roundId: UUID().uuidString,
            game: gameName,
            dst: "\(dstIndex)",
            // The Hundred score is the putt count - lower is better
            score: putts,
            hits: score,
            putts: putts,
            percent: percent,
            hitsPerSequence: hitsPerRound,
            puttsPerSequence: puttsPerRoundList,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst,
            chosenTags: finishedEarly ? ["Incomplete"] : nil
        )
    }
}
