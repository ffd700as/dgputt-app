import SwiftUI

/// Main content view that routes between waiting, playing, and complete screens.
struct ContentView: View {
    @EnvironmentObject var watchSession: WatchSession
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        switch gameManager.currentScreen {
        case .waiting:
            WaitingView()
        case .playing:
            GamePlayView()
        case .complete:
            RoundCompleteView()
        }
    }
}
