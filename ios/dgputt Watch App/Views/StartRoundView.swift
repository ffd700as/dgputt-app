import SwiftUI

/// Lets the user start a round directly from the watch, without opening the
/// game on the phone first. Only shown when the phone has synced a logged-in
/// user state; games are filtered by the same entitlement rules as the app.
struct StartRoundView: View {
    let userState: WatchUserState
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text("START A PRACTICE ROUND")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                // Two-column card grid, mirroring the phone app's games tab
                let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 2)
                LazyVGrid(columns: columns, spacing: 5) {
                    ForEach(WatchGameInfo.available(for: userState)) { game in
                        gameCard(game)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }

    @ViewBuilder
    private func gameCard(_ game: WatchGameInfo) -> some View {
        switch game.id {
        case "stormputt":
            Button {
                gameManager.startGame(from: [
                    "game": "stormputt",
                    "distances": userState.dstNormal,
                ])
            } label: {
                GameCardLabel(game: game)
            }
            .buttonStyle(.plain)
        case "froysa":
            Button {
                gameManager.startGame(from: [
                    "game": "froysa",
                    "distances": userState.dstFull,
                ])
            } label: {
                GameCardLabel(game: game)
            }
            .buttonStyle(.plain)
        case "twenty", "fifty", "hundred":
            NavigationLink {
                SingleDistancePicker(gameId: game.id, userState: userState)
            } label: {
                GameCardLabel(game: game)
            }
            .buttonStyle(.plain)
        case "jyly":
            NavigationLink {
                JylyOptionsView(userState: userState)
            } label: {
                GameCardLabel(game: game)
            }
            .buttonStyle(.plain)
        default:
            EmptyView()
        }
    }
}

/// Card for a startable game: icon above the name, both in the game's
/// color on a subtly tinted surface - like the phone app's game tiles.
private struct GameCardLabel: View {
    let game: WatchGameInfo

    var body: some View {
        VStack(spacing: 3) {
            Image(systemName: game.icon)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(game.color)
            Text(game.title.lowercased())
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(game.color)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, minHeight: 58)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(DgputtTheme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(game.color.opacity(0.08))
                )
        )
    }
}

/// Distance chooser for the fixed-distance games Twenty and Fifty
/// (mirrors the phone's DistanceChooser).
struct SingleDistancePicker: View {
    let gameId: String
    let userState: WatchUserState
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                Text("CHOOSE DISTANCE")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 4)

                let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 3)
                LazyVGrid(columns: columns, spacing: 5) {
                    ForEach(Array(userState.dstFull.enumerated()), id: \.offset) { index, label in
                        Button {
                            gameManager.startGame(from: [
                                "game": gameId,
                                "dstIndex": index,
                                "dstLabel": label,
                                "distances": userState.dstFull,
                            ])
                        } label: {
                            Text(label)
                                .font(.system(.caption, design: .rounded).weight(.semibold))
                                .frame(maxWidth: .infinity, minHeight: 32)
                                .foregroundStyle(DgputtTheme.textPrimary)
                                .background(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .fill(DgputtTheme.surfaceRaised)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

/// Mode chooser for JYLY (mirrors the phone's pre-game screen):
/// Normal or Long distances, and Rated/Unrated (Long is always rated).
struct JylyOptionsView: View {
    let userState: WatchUserState
    @EnvironmentObject var gameManager: GameManager

    @State private var isNormal = true
    @State private var isRated = true

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                optionToggle(
                    title: "DISTANCE",
                    options: ("Normal", "Long"),
                    firstSelected: isNormal
                ) { first in
                    isNormal = first
                    if !first { isRated = true }
                }

                optionToggle(
                    title: "RATING",
                    options: ("Rated", "Unrated"),
                    firstSelected: isRated,
                    disabled: !isNormal
                ) { first in
                    isRated = first
                }

                Button {
                    gameManager.startGame(from: [
                        "game": "jyly",
                        "dstIndex": isNormal ? 0 : 1,
                        "rated": isNormal ? isRated : true,
                        "distances": isNormal ? userState.dstNormal : userState.dstLong,
                    ])
                } label: {
                    Text("Start")
                }
                .buttonStyle(ScoreButtonStyle(fill: DgputtTheme.yellow, foreground: DgputtTheme.onYellow))
                .padding(.top, 2)
            }
            .padding(.horizontal, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }

    @ViewBuilder
    private func optionToggle(
        title: String,
        options: (String, String),
        firstSelected: Bool,
        disabled: Bool = false,
        onSelect: @escaping (Bool) -> Void
    ) -> some View {
        VStack(spacing: 3) {
            Text(title)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(DgputtTheme.textMuted)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 4) {
                toggleSegment(options.0, selected: firstSelected, disabled: disabled) { onSelect(true) }
                toggleSegment(options.1, selected: !firstSelected, disabled: disabled) { onSelect(false) }
            }
        }
        .opacity(disabled ? 0.45 : 1)
    }

    private func toggleSegment(
        _ label: String,
        selected: Bool,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity, minHeight: 30)
                .foregroundStyle(selected ? DgputtTheme.onYellow : DgputtTheme.textPrimary)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(selected ? DgputtTheme.yellow : DgputtTheme.surfaceRaised)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }
}
