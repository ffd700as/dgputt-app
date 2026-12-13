import SwiftUI

/// Shown after a round is completed on the watch.
struct RoundCompleteView: View {
    @EnvironmentObject var gameManager: GameManager

    var body: some View {
        if let result = gameManager.lastResult {
            ScrollView {
                VStack(spacing: 10) {
                    ZStack {
                        Circle()
                            .fill(DgputtTheme.hit.opacity(0.18))
                            .frame(width: 52, height: 52)
                        Image(systemName: "checkmark")
                            .font(.system(size: 24, weight: .bold, design: .rounded))
                            .foregroundStyle(DgputtTheme.hit)
                    }

                    Text("Round complete")
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(DgputtTheme.textPrimary)

                    HStack(spacing: 6) {
                        if result.game.hasPrefix("jyly") {
                            // JYLY score is distance-weighted points, not hits
                            StatTile(label: "Score", value: "\(result.score)")
                            StatTile(label: "Hits", value: "\(result.hits)/\(result.putts)", accent: DgputtTheme.yellow)
                        } else {
                            StatTile(label: "Score", value: "\(result.hits)/\(result.putts)")
                            StatTile(label: "Hit %", value: "\(Int(result.percent))%", accent: DgputtTheme.yellow)
                        }
                    }

                    Label("Saved to phone", systemImage: "iphone")
                        .font(.system(size: 11, design: .rounded))
                        .foregroundStyle(DgputtTheme.textMuted)

                    Button {
                        gameManager.reset()
                    } label: {
                        Text("Done")
                    }
                    .buttonStyle(ScoreButtonStyle(fill: DgputtTheme.surfaceRaised, foreground: DgputtTheme.textPrimary))
                    .padding(.top, 2)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .dgputtBackground()
        }
    }
}