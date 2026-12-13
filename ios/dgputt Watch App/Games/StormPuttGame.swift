import Combine
import Foundation

/// StormPutt game logic for the watch.
///
/// 6 stations × 6 putts = 36 total putts.
/// Each station uses a different distance from the normal range.
/// Score buttons: 0–6 hits per station.
///
/// Note: hitsPerDst/puttsPerDst are indexed at gameInit+1 (indices 1–6),
/// matching the Flutter implementation's quirk. Index 0 is always 0.
class StormPuttGame: ObservableObject, GameProtocol {
    let gameName = "stormputt"
    let maxHits = 6
    let distances: [String]
    let statsKey = "stormputt"
    let maxScore = 36

    private let stations = 6
    private let puttsPerStation = 6

    @Published private(set) var gameInit = 0
    @Published private(set) var score = 0
    @Published private(set) var percent: Double = 0.0
    @Published private(set) var hitsPerSequence: [Int]
    @Published private(set) var puttsPerSequence: [Int]
    @Published private(set) var hitsPerDst: [Int]
    @Published private(set) var puttsPerDst: [Int]

    init(distances: [String]) {
        self.distances = distances
        self.hitsPerSequence = Array(repeating: 0, count: 6)
        self.puttsPerSequence = Array(repeating: 6, count: 6)
        self.hitsPerDst = Array(repeating: 0, count: 12)
        self.puttsPerDst = Array(repeating: 0, count: 12)
    }

    var state: GameState {
        GameState(
            gameInit: gameInit,
            finishedInit: stations,
            score: score,
            hits: score,
            putts: gameInit * puttsPerStation,
            percent: percent,
            hitsPerSequence: hitsPerSequence,
            puttsPerSequence: puttsPerSequence,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst,
            currentDistanceLabel: gameInit < distances.count ? distances[gameInit] : "",
            maxHits: maxHits
        )
    }

    func setScore(hits: Int) {
        guard gameInit < stations else { return }

        // Match Flutter's indexing: hitsPerDst/puttsPerDst at gameInit + 1
        puttsPerDst[gameInit + 1] = puttsPerStation
        hitsPerDst[gameInit + 1] = hits
        hitsPerSequence[gameInit] = hits

        score = hitsPerDst.reduce(0, +)
        let totalPutts = puttsPerDst.reduce(0, +)
        percent = totalPutts > 0 ? (Double(score) / Double(totalPutts)) * 100.0 : 0.0

        gameInit += 1
    }

    func goBack() {
        if gameInit <= 1 {
            // Reset everything
            puttsPerDst[0] = 0
            hitsPerDst[0] = 0
            hitsPerSequence[0] = 0
            score = 0
            percent = 0.0
            gameInit = 0
        } else {
            gameInit -= 1
            score = score - hitsPerDst[gameInit + 1]
            puttsPerDst[gameInit + 1] = 0
            hitsPerDst[gameInit + 1] = 0
            hitsPerSequence[gameInit] = 0
            let totalPutts = puttsPerDst.reduce(0, +)
            percent = totalPutts > 0 ? (Double(score) / Double(totalPutts)) * 100.0 : 0.0
        }
    }

    func buildResult() -> GameResult {
        GameResult(
            roundId: UUID().uuidString,
            game: gameName,
            dst: "",
            score: score,
            hits: score,
            putts: stations * puttsPerStation, // 36
            percent: percent,
            hitsPerSequence: hitsPerSequence,
            puttsPerSequence: puttsPerSequence,
            hitsPerDst: hitsPerDst,
            puttsPerDst: puttsPerDst
        )
    }
}
