import WatchKit

/// Keeps the app running during an active round.
///
/// A putting round takes 20–30 minutes and watchOS suspends apps seconds
/// after wrist-down. An extended runtime session (mind-and-body, declared in
/// WKBackgroundModes) keeps the app alive between putts. Best effort: if the
/// session fails or expires, scoring still works whenever the app is
/// foregrounded, and RoundPersistence guards against losing the round.
final class RuntimeSessionManager: NSObject, WKExtendedRuntimeSessionDelegate {
    static let shared = RuntimeSessionManager()

    private var session: WKExtendedRuntimeSession?

    private override init() {
        super.init()
    }

    /// Start a session if none is running. Safe to call repeatedly; scoring
    /// actions call this so a failed start is retried on the next putt.
    func beginRound() {
        if let session, session.state == .running || session.state == .scheduled {
            return
        }
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        session.start()
        self.session = session
    }

    func endRound() {
        session?.invalidate()
        session = nil
    }

    // MARK: - WKExtendedRuntimeSessionDelegate

    func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    func extendedRuntimeSession(
        _ extendedRuntimeSession: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
        error: Error?
    ) {
        if let error {
            print("RuntimeSessionManager: session invalidated: \(error.localizedDescription)")
        }
        if extendedRuntimeSession === session {
            session = nil
        }
    }
}
