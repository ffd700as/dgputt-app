import Combine
import Foundation
import WatchConnectivity
import WatchKit

/// Manages WatchConnectivity session on the watchOS side.
///
/// Responsibilities:
/// - Receive game configuration from the phone (applicationContext)
/// - Send live score updates to the phone (sendMessage)
/// - Send final round result to the phone (updateApplicationContext)
class WatchSession: NSObject, ObservableObject, WCSessionDelegate {
    static let shared = WatchSession()

    private let session = WCSession.default

    /// Current game configuration received from the phone.
    var gameConfig: [String: Any]? {
        willSet { objectWillChange.send() }
    }

    /// Whether the phone companion is reachable.
    @Published var isPhoneReachable = false

    /// Login/entitlement state and distance lists synced from the phone.
    @Published var userState: WatchUserState?

    /// Career stats (avg/PB) for the active game, synced from the phone.
    @Published var roundStats: RoundStats?

    private static let userStateKey = "phoneUserState"

    private override init() {
        super.init()
        if let dict = UserDefaults.standard.dictionary(forKey: Self.userStateKey) {
            userState = WatchUserState(dict: dict)
        }
    }

    /// Activate the WCSession. Call this on app launch.
    func activate() {
        guard WCSession.isSupported() else { return }
        session.delegate = self
        session.activate()
    }

    // MARK: - Sending to Phone

    /// Send a live score update to the phone (fast, requires reachable).
    /// Falls back silently if phone is not reachable.
    func sendScoreUpdate(_ state: [String: Any]) {
        var message = state
        message["type"] = "scoreUpdate"

        guard session.isReachable else { return }
        session.sendMessage(message, replyHandler: nil) { error in
            print("WatchSession: sendMessage error: \(error.localizedDescription)")
        }
    }

    /// Notify the phone that a round has started. The stats key lets the
    /// phone respond with career stats for the progress page.
    func sendRoundStarted(game: String, statsKey: String) {
        let message: [String: Any] = [
            "type": "roundStarted",
            "game": game,
            "statsKey": statsKey,
        ]
        guard session.isReachable else { return }
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    /// Notify the phone that the round was cancelled.
    func sendRoundCancelled() {
        let message: [String: Any] = ["type": "roundCancelled"]
        guard session.isReachable else { return }
        session.sendMessage(message, replyHandler: nil, errorHandler: nil)
    }

    /// Queue the final round result and try to deliver it.
    ///
    /// Delivery is at-least-once: the result stays in the queue until the
    /// phone acknowledges it, and the phone deduplicates on roundId.
    func sendResult(_ result: [String: Any]) {
        ResultQueue.enqueue(result)
        flushResults()
    }

    /// Push all unacknowledged results to the phone: the full queue via
    /// applicationContext (delivered in the background eventually), plus a
    /// direct message when reachable (wakes the phone app immediately).
    func flushResults() {
        guard !ResultQueue.isEmpty else { return }

        let payload: [String: Any] = [
            "type": "results",
            "pending": ResultQueue.pending,
            "timestamp": Date().timeIntervalSince1970,
        ]

        do {
            try session.updateApplicationContext(payload)
        } catch {
            print("WatchSession: updateApplicationContext error: \(error.localizedDescription)")
        }

        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil) { error in
                print("WatchSession: result message error: \(error.localizedDescription)")
            }
        }
    }

    // MARK: - WCSessionDelegate

    func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
            // Retry delivery of any queued results
            self.flushResults()
        }
        // Pick up context that arrived while the watch app wasn't running -
        // it's only delivered through the property, not the delegate.
        let pending = session.receivedApplicationContext
        if !pending.isEmpty {
            self.session(session, didReceiveApplicationContext: pending)
        }
    }

    /// Receive game configuration from the phone.
    func session(
        _ session: WCSession,
        didReceiveApplicationContext applicationContext: [String: Any]
    ) {
        DispatchQueue.main.async {
            // User state rides along on every context update
            if let stateDict = applicationContext["userState"] as? [String: Any],
               let state = WatchUserState(dict: stateDict) {
                self.userState = state
                UserDefaults.standard.set(stateDict, forKey: Self.userStateKey)
            }

            // Career stats for the active game
            if let statsDict = applicationContext["roundStats"] as? [String: Any] {
                self.roundStats = RoundStats(dict: statsDict)
            }

            // Prune the result queue for rounds the phone has processed
            if let acked = applicationContext["ackedRounds"] as? [String] {
                _ = ResultQueue.prune(ackedRoundIds: acked)
            }

            let type = applicationContext["type"] as? String
            if type == "config" {
                let isNewConfig = self.gameConfig == nil
                self.gameConfig = applicationContext
                // Tap the wrist so the user knows a game is ready to start
                if isNewConfig {
                    WKInterfaceDevice.current().play(.notification)
                }
            } else if type == "clear" {
                self.gameConfig = nil
            }
        }
    }

    func sessionReachabilityDidChange(_ session: WCSession) {
        DispatchQueue.main.async {
            self.isPhoneReachable = session.isReachable
            // Phone just came within reach: retry queued results
            if session.isReachable {
                self.flushResults()
            }
        }
    }
}
