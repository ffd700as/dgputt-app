import SwiftUI

/// The main game screen shown during active play.
///
/// - Horizontal pages: left = controls, center = game (default)
/// - Vertical pages (center): gameplay + game-specific stat pages
///   (per distance for StormPutt/JYLY, per round for Fifty/JYLY)
struct GamePlayView: View {
    @EnvironmentObject var gameManager: GameManager
    @EnvironmentObject var watchSession: WatchSession
    @State private var horizontalPage: Int = 1
    @State private var showTagPicker = false

    var body: some View {
        if let game = gameManager.currentGame {
            let state = game.state

            TabView(selection: $horizontalPage) {
                controlsPage(state: state)
                    .tag(0)

                mainGamePage(state: state, game: game)
                    .tag(1)
            }
            .tabViewStyle(.page)
            .sheet(isPresented: $showTagPicker) {
                TagPickerView(tags: watchSession.userState?.tags ?? WatchTag.defaults)
            }
        }
    }

    // MARK: - Horizontal pages

    @ViewBuilder
    private func controlsPage(state: GameState) -> some View {
        ScrollView {
        VStack(spacing: 12) {
            VStack(spacing: 1) {
                Text("ROUND")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
                Text("\(state.score) · \(Int(state.percent))%")
                    .font(.system(.title3, design: .rounded).weight(.bold))
                    .foregroundStyle(DgputtTheme.textPrimary)
            }

            Button {
                showTagPicker = true
            } label: {
                Label(
                    gameManager.chosenTags.isEmpty
                        ? "Tags"
                        : "Tags · \(gameManager.chosenTags.count)",
                    systemImage: "tag"
                )
                .font(.system(.body, design: .rounded).weight(.medium))
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(DgputtTheme.yellow)

            // Hundred is open-ended: allow stopping before 100 hits
            // (saved with the "Incomplete" tag, like in the app)
            if gameManager.currentGame is HundredGame,
               state.gameInit > 0, !state.isFinished {
                Button {
                    gameManager.finishEarly()
                    horizontalPage = 1
                } label: {
                    Label("Finish early", systemImage: "flag.fill")
                        .font(.system(.body, design: .rounded).weight(.medium))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .tint(DgputtTheme.warning)
            }

            Button(role: .destructive) {
                gameManager.cancelRound()
            } label: {
                Label("Cancel", systemImage: "xmark")
                    .font(.system(.body, design: .rounded).weight(.medium))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .tint(DgputtTheme.miss)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }

    @ViewBuilder
    private func mainGamePage(state: GameState, game: any GameProtocol) -> some View {
        TabView {
            gameplayPage(state: state, game: game)

            statPages(state: state, game: game)
        }
        .tabViewStyle(.verticalPage)
    }

    // MARK: - Vertical pages

    @ViewBuilder
    private func gameplayPage(state: GameState, game: any GameProtocol) -> some View {
        VStack(spacing: 7) {
            if game is HundredGame {
                // Open-ended: progress toward 100 hits instead of stations
                HitsProgressBar(hits: state.hits, target: game.maxScore)
                    .padding(.top, 2)
            } else {
                StationProgressBar(
                    total: state.finishedInit,
                    current: state.gameInit,
                    hitsPerStation: state.hitsPerSequence,
                    maxHits: state.maxHits
                )
                .padding(.top, 2)
            }

            if state.isFinished {
                finishedSection(state: state, game: game)
            } else {
                VStack(spacing: 0) {
                    Text(roundLabel(state: state, game: game))
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(DgputtTheme.textMuted)
                    Text(state.currentDistanceLabel)
                        .font(.system(.title2, design: .rounded).weight(.heavy))
                        .foregroundStyle(DgputtTheme.yellow)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                }

                scoreButtons(maxHits: state.maxHits, canUndo: state.gameInit > 0)

                Text(scoreLine(state: state, game: game))
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
            }
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }

    /// Game-specific stat pages. Always reachable, also before the first putt.
    @ViewBuilder
    private func statPages(state: GameState, game: any GameProtocol) -> some View {
        if let hundred = game as? HundredGame {
            // Hundred's avg/PB are putt counts, so it gets its own pace page
            HundredProgressPage(game: hundred, stats: watchSession.roundStats)
            HundredRoundsPage(game: hundred)
        } else {
            ProgressPage(
                state: state,
                maxScore: game.maxScore,
                statsKey: game.statsKey,
                stats: watchSession.roundStats
            )
        }

        if let jyly = game as? JylyGame {
            JylyDistancePage(game: jyly)
            JylyRoundsPage(game: jyly)
        } else if let froysa = game as? FroysaGame {
            FroysaDistancePage(game: froysa)
            FroysaSetsPage(game: froysa)
        } else if let fixed = game as? FixedDistanceGame {
            RoundSheetPage(state: state, dstLabel: fixed.dstLabel)
        } else if game is StormPuttGame {
            StormputtDistancePage(state: state, distances: game.distances)
        }
    }

    private func roundLabel(state: GameState, game: any GameProtocol) -> String {
        if game is HundredGame {
            // No fixed round count
            return "ROUND \(state.gameInit + 1)"
        }
        let word = game is StormPuttGame ? "STATION" : "ROUND"
        return "\(word) \(min(state.gameInit + 1, state.finishedInit))/\(state.finishedInit)"
    }

    private func scoreLine(state: GameState, game: any GameProtocol) -> String {
        if let jyly = game as? JylyGame {
            return "Score \(state.score) · \(jyly.puttsLeft) putts left"
        }
        if game is HundredGame {
            return "\(state.hits)/100 hits · \(state.putts) putts"
        }
        return "Score \(state.score) · \(Int(state.percent))%"
    }

    // MARK: - Components

    @ViewBuilder
    private func finishedSection(state: GameState, game: any GameProtocol) -> some View {
        VStack(spacing: 8) {
            Text("Round complete")
                .font(.system(.headline, design: .rounded))
                .foregroundStyle(DgputtTheme.hit)

            HStack(spacing: 6) {
                if game is JylyGame {
                    // JYLY score is distance-weighted points, not hits
                    StatTile(label: "Score", value: "\(state.score)")
                    StatTile(label: "Hits", value: "\(state.hits)/\(state.putts)", accent: DgputtTheme.yellow)
                } else if game is HundredGame {
                    // Hundred's score is the putt count - lower is better
                    StatTile(label: "Hits", value: "\(state.hits)/100")
                    StatTile(label: "Putts", value: "\(state.putts)", accent: DgputtTheme.yellow)
                } else {
                    StatTile(label: "Score", value: "\(state.score)/\(state.putts)")
                    StatTile(label: "Hit %", value: "\(Int(state.percent))%", accent: DgputtTheme.yellow)
                }
            }

            HStack(spacing: 6) {
                Button {
                    gameManager.undoLast()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                        .frame(maxWidth: .infinity, minHeight: 38)
                }
                .buttonStyle(.bordered)
                .tint(DgputtTheme.warning)

                Button {
                    gameManager.finishRound()
                } label: {
                    Text("Save")
                        .font(.system(.headline, design: .rounded))
                        .frame(maxWidth: .infinity, minHeight: 38)
                }
                .buttonStyle(.borderedProminent)
                .tint(DgputtTheme.hit)
            }
        }
    }

    @ViewBuilder
    private func scoreButtons(maxHits: Int, canUndo: Bool) -> some View {
        let columns = [GridItem(.adaptive(minimum: 40), spacing: 5)]

        LazyVGrid(columns: columns, spacing: 5) {
            ForEach(0...maxHits, id: \.self) { hits in
                Button {
                    gameManager.scoreHits(hits)
                } label: {
                    Text("\(hits)")
                }
                .buttonStyle(ScoreButtonStyle(
                    fill: fill(for: hits, maxHits: maxHits),
                    foreground: foreground(for: hits, maxHits: maxHits)
                ))
            }

            if canUndo {
                Button {
                    gameManager.undoLast()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(ScoreButtonStyle(
                    fill: DgputtTheme.surfaceRaised,
                    foreground: DgputtTheme.warning
                ))
            }
        }
    }

    private func fill(for hits: Int, maxHits: Int) -> Color {
        if hits == 0 { return DgputtTheme.miss }
        if hits == maxHits { return DgputtTheme.hit }
        let ratio = Double(hits) / Double(maxHits)
        return DgputtTheme.hit.opacity(0.12 + ratio * 0.5)
    }

    private func foreground(for hits: Int, maxHits: Int) -> Color {
        (hits == 0 || hits == maxHits) ? .white : DgputtTheme.textPrimary
    }
}