import Combine
import SwiftUI
import WatchKit
import WidgetKit

@main
struct DgputtWatchApp: App {
    @StateObject private var watchSession = WatchSession.shared
    @StateObject private var gameManager = GameManager()

    init() {
        WatchSession.shared.activate()
        // Kick WidgetKit on every launch: freshly installed (TestFlight)
        // builds can leave the Smart Stack widget stuck on its placeholder
        // until the containing app requests a timeline reload.
        WidgetCenter.shared.reloadAllTimelines()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(watchSession)
                .environmentObject(gameManager)
        }
    }
}

/// Manages the active game instance and navigation state.
class GameManager: ObservableObject {
    enum Screen {
        case waiting
        case playing
        case complete
    }

    @Published var currentScreen: Screen = .waiting
    @Published var currentGame: (any GameProtocol)?
    @Published var lastResult: GameResult?

    /// Tags the user has selected for the current round.
    @Published var chosenTags: [String] = []

    /// Config used to start the current game, kept for persistence.
    private var activeConfig: [String: Any]?

    init() {
        restoreActiveRound()
    }

    /// Create a game instance from a phone config. Returns nil for unknown games.
    private func makeGame(from config: [String: Any]) -> (any GameProtocol)? {
        switch config["game"] as? String {
        case "stormputt":
            let distances = (config["distances"] as? [String]) ?? []
            return StormPuttGame(distances: distances)
        case "fifty":
            let dstIndex = config["dstIndex"] as? Int ?? 0
            let dstLabel = config["dstLabel"] as? String ?? ""
            let distances = (config["distances"] as? [String]) ?? []
            return FixedDistanceGame(
                resultName: "Fifty", statsPrefix: "fifty", rounds: 10,
                dstIndex: dstIndex, dstLabel: dstLabel, distances: distances
            )
        case "twenty":
            let dstIndex = config["dstIndex"] as? Int ?? 0
            let dstLabel = config["dstLabel"] as? String ?? ""
            let distances = (config["distances"] as? [String]) ?? []
            return FixedDistanceGame(
                resultName: "twenty", statsPrefix: "twenty", rounds: 4,
                dstIndex: dstIndex, dstLabel: dstLabel, distances: distances
            )
        case "jyly":
            let dstIndex = config["dstIndex"] as? Int ?? 0
            let distances = (config["distances"] as? [String]) ?? []
            let rated = config["rated"] as? Bool ?? true
            return JylyGame(dstIndex: dstIndex, distances: distances, rated: rated)
        case "froysa":
            let distances = (config["distances"] as? [String]) ?? []
            return FroysaGame(distances: distances)
        case "hundred":
            let dstIndex = config["dstIndex"] as? Int ?? 0
            let dstLabel = config["dstLabel"] as? String ?? ""
            let distances = (config["distances"] as? [String]) ?? []
            return HundredGame(dstIndex: dstIndex, dstLabel: dstLabel, distances: distances)
        default:
            return nil
        }
    }

    /// Create and start a game from the received config.
    func startGame(from config: [String: Any]) {
        guard let gameName = config["game"] as? String,
              let game = makeGame(from: config) else { return }

        currentGame = game
        activeConfig = config
        chosenTags = []
        currentScreen = .playing
        RoundPersistence.save(config: config, hits: [], tags: [])
        RuntimeSessionManager.shared.beginRound()
        WatchSession.shared.sendRoundStarted(game: gameName, statsKey: game.statsKey)
    }

    /// Resume a round that was interrupted by the app being killed.
    /// The saved hits are replayed through setScore to rebuild full state.
    private func restoreActiveRound() {
        guard let saved = RoundPersistence.load(),
              let game = makeGame(from: saved.config) else { return }

        for hits in saved.hits {
            game.setScore(hits: hits)
        }
        currentGame = game
        activeConfig = saved.config
        chosenTags = saved.tags
        currentScreen = .playing
        RuntimeSessionManager.shared.beginRound()
    }

    /// Record a score and send live update to phone.
    func scoreHits(_ hits: Int) {
        guard let game = currentGame else { return }
        game.setScore(hits: hits)
        objectWillChange.send()

        let state = game.state
        WKInterfaceDevice.current().play(state.isFinished ? .success : .start)
        persistProgress(state: state)
        // Retries silently if the initial session start failed
        RuntimeSessionManager.shared.beginRound()
        sendLiveUpdate(state: state)
    }

    /// Undo last entry and send live update.
    func undoLast() {
        guard let game = currentGame else { return }
        game.goBack()
        objectWillChange.send()
        WKInterfaceDevice.current().play(.click)
        persistProgress(state: game.state)
        sendLiveUpdate(state: game.state)
    }

    /// Finish a Hundred round before reaching 100 hits. The round gets the
    /// "Incomplete" tag when saved.
    func finishEarly() {
        guard let hundred = currentGame as? HundredGame else { return }
        hundred.finishEarly()
        objectWillChange.send()
        WKInterfaceDevice.current().play(.stop)
        sendLiveUpdate(state: hundred.state)
    }

    /// Cancel the current round.
    func cancelRound() {
        WatchSession.shared.sendRoundCancelled()
        endActiveRound()
        currentScreen = .waiting
    }

    /// Toggle a round tag on/off.
    func toggleTag(_ title: String) {
        if let index = chosenTags.firstIndex(of: title) {
            chosenTags.remove(at: index)
        } else {
            chosenTags.append(title)
        }
        if let game = currentGame {
            persistProgress(state: game.state)
        }
    }

    /// Complete the round and send result to phone.
    func finishRound() {
        guard let game = currentGame else { return }
        var result = game.buildResult()
        // Merge user tags with game-generated ones (e.g. "Incomplete")
        if !chosenTags.isEmpty {
            result.chosenTags = (result.chosenTags ?? []) + chosenTags
        }
        lastResult = result
        WatchSession.shared.sendResult(result.toDictionary())
        WKInterfaceDevice.current().play(.success)
        RoundPersistence.clear()
        RuntimeSessionManager.shared.endRound()
        let title = WatchGameInfo.info(for: gameId(for: game))?.title ?? result.game
        SharedRoundStore.saveLastRound(result, title: title)
        currentScreen = .complete
    }

    /// The catalog id for a running game ("jylylong" results still belong
    /// to the "jyly" catalog entry).
    private func gameId(for game: any GameProtocol) -> String {
        switch game {
        case is StormPuttGame: return "stormputt"
        case is FroysaGame: return "froysa"
        case is HundredGame: return "hundred"
        case let fixed as FixedDistanceGame: return fixed.statsKey.hasPrefix("twenty") ? "twenty" : "fifty"
        default: return "jyly"
        }
    }

    /// Save the completed rounds so the game can be rebuilt after a kill.
    private func persistProgress(state: GameState) {
        guard let config = activeConfig else { return }
        let hits = Array(state.hitsPerSequence.prefix(state.gameInit))
        RoundPersistence.save(config: config, hits: hits, tags: chosenTags)
    }

    private func endActiveRound() {
        currentGame = nil
        activeConfig = nil
        chosenTags = []
        RoundPersistence.clear()
        RuntimeSessionManager.shared.endRound()
    }

    /// Send current game state to phone for live mirroring.
    private func sendLiveUpdate(state: GameState) {
        var payload: [String: Any] = [
            "gameInit": state.gameInit,
            "score": state.score,
            "hits": state.hits,
            "putts": state.putts,
            "percent": state.percent,
            "hitsPerSequence": state.hitsPerSequence,
            "puttsPerSequence": state.puttsPerSequence,
            "hitsPerDst": state.hitsPerDst,
            "puttsPerDst": state.puttsPerDst,
        ]
        if let jyly = currentGame as? JylyGame {
            payload["roundDst"] = jyly.roundDst
            payload["totalHits"] = jyly.totalHits
        }
        WatchSession.shared.sendScoreUpdate(payload)
    }

    /// Reset after viewing the result screen.
    func reset() {
        endActiveRound()
        lastResult = nil
        currentScreen = .waiting
    }
}
