import SwiftUI

/// Shown when no game is active.
///
/// Priority:
/// 1. A game config pushed from the phone → ready-to-start screen
/// 2. Logged-in user state synced from the phone → start a round on the watch
/// 3. Neither → prompt to open/log in to the phone app
struct WaitingView: View {
    @EnvironmentObject var watchSession: WatchSession
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        NavigationStack {
            Group {
                if let config = watchSession.gameConfig {
                    VStack(spacing: 10) {
                        gameReadyView(config: config)
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .dgputtBackground()
                } else if let userState = watchSession.userState, userState.loggedIn {
                    StartRoundView(userState: userState)
                } else {
                    VStack(spacing: 10) {
                        noConfigView()
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .dgputtBackground()
                }
            }
        }
        .onAppear {
            #if targetEnvironment(simulator)
            // No paired phone in the simulator: seed a logged-in user state
            // so the standalone start flow can be tested.
            if watchSession.userState == nil {
                watchSession.userState = WatchUserState(dict: [
                    "loggedIn": true,
                    "fullAccess": true,
                    "dstNormal": ["5m", "6m", "7m", "8m", "9m", "10m"],
                    "dstLong": ["10m", "11m", "12m", "13m", "14m", "15m"],
                    "dstFull": ["4m", "5m", "6m", "7m", "8m", "9m",
                                "10m", "11m", "12m", "13m", "14m", "15m"],
                ])
            }
            #endif
        }
    }

    private func iconName(for game: String) -> String {
        WatchGameInfo.info(for: game)?.icon ?? "figure.disc.sports"
    }

    private func gameColor(for game: String) -> Color {
        WatchGameInfo.info(for: game)?.color ?? DgputtTheme.yellow
    }

    private func gameTitle(for game: String) -> String {
        WatchGameInfo.info(for: game)?.title ?? game.capitalized
    }

    /// Secondary line under the game name (distance or mode).
    private func subtitle(for config: [String: Any]) -> String? {
        if let dstLabel = config["dstLabel"] as? String {
            return dstLabel
        }
        if (config["game"] as? String) == "jyly" {
            let mode = (config["dstIndex"] as? Int ?? 0) == 0 ? "Normal" : "Long"
            let rated = config["rated"] as? Bool ?? true
            return rated ? "\(mode) · Rated" : "\(mode) · Unrated"
        }
        return nil
    }

    @ViewBuilder
    private func gameReadyView(config: [String: Any]) -> some View {
        let gameName = (config["game"] as? String) ?? "Game"
        let dstLabel = subtitle(for: config)
        let accent = gameColor(for: gameName)

        ZStack {
            Circle()
                .fill(accent.opacity(0.18))
                .frame(width: 50, height: 50)
            Image(systemName: iconName(for: gameName))
                .font(.title2)
                .foregroundStyle(accent)
        }

        Text(gameTitle(for: gameName))
            .font(.system(.headline, design: .rounded))
            .foregroundStyle(DgputtTheme.textPrimary)

        if let dst = dstLabel {
            Text(dst)
                .font(.system(.body, design: .rounded))
                .foregroundStyle(DgputtTheme.textMuted)
        }

        Button {
            gameManager.startGame(from: config)
        } label: {
            Text("Start")
        }
        .buttonStyle(ScoreButtonStyle(fill: DgputtTheme.yellow, foreground: DgputtTheme.onYellow))
        .padding(.top, 2)
    }

    @ViewBuilder
    private func noConfigView() -> some View {
        Image(systemName: "iphone.radiowaves.left.and.right")
            .font(.title2)
            .foregroundStyle(DgputtTheme.textMuted)

        Text(watchSession.userState == nil
             ? "Open a game\non your phone"
             : "Log in to dgputt\non your phone")
            .font(.system(.body, design: .rounded))
            .multilineTextAlignment(.center)
            .foregroundStyle(DgputtTheme.textMuted)
    }
}
