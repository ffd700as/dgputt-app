import Foundation

/// Persistent queue of round results awaiting phone acknowledgement.
///
/// applicationContext only holds the latest value, so a second round played
/// out of phone range would overwrite the first. Instead every result is
/// queued here (surviving app restarts), the whole queue is sent on each
/// flush, and entries are only removed once the phone confirms processing
/// via the ackedRounds list in its context updates.
enum ResultQueue {
    private static let key = "pendingResults"

    static var pending: [[String: Any]] {
        UserDefaults.standard.array(forKey: key) as? [[String: Any]] ?? []
    }

    static var isEmpty: Bool {
        pending.isEmpty
    }

    static func enqueue(_ result: [String: Any]) {
        var queue = pending
        queue.append(result)
        UserDefaults.standard.set(queue, forKey: key)
    }

    /// Remove results the phone has confirmed. Returns true if anything
    /// was removed.
    static func prune(ackedRoundIds: [String]) -> Bool {
        let queue = pending
        let remaining = queue.filter { result in
            guard let id = result["roundId"] as? String else { return false }
            return !ackedRoundIds.contains(id)
        }
        guard remaining.count != queue.count else { return false }
        UserDefaults.standard.set(remaining, forKey: key)
        return true
    }
}
