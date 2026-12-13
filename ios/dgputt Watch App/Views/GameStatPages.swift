import SwiftUI

/// Game-specific vertical stat pages shown below the gameplay page.
///
/// Each game gets its own focus area:
/// - StormPutt: per-distance results (one station per distance)
/// - Fifty: per-round sheet (one distance, 10 rounds)
/// - JYLY: per-distance results + per-round sheet (dynamic distances, 20 rounds)

// MARK: - StormPutt: per distance

struct StormputtDistancePage: View {
    let state: GameState
    let distances: [String]

    var body: some View {
        ScrollView {
            VStack(spacing: 5) {
                StatPageHeader(title: "PER DISTANCE")

                LazyVGrid(columns: distanceGridColumns, spacing: 5) {
                    ForEach(0..<state.finishedInit, id: \.self) { i in
                        let label = i < distances.count ? distances[i] : "\(i + 1)"
                        // Matches Flutter's indexing quirk: station i lives at index i+1
                        let hits = state.hitsPerDst[i + 1]
                        let putts = state.puttsPerDst[i + 1]
                        let played = i < state.gameInit

                        DistanceCard(
                            label: label,
                            value: played ? "\(hits)/\(putts)" : "–",
                            valueColor: played
                                ? ratioColor(hits: hits, putts: putts)
                                : DgputtTheme.textMuted,
                            isCurrent: i == state.gameInit && !state.isFinished
                        )
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - Fifty/Twenty: per round

struct RoundSheetPage: View {
    let state: GameState
    let dstLabel: String

    var body: some View {
        VStack(spacing: 6) {
            StatPageHeader(title: "ROUNDS · \(dstLabel)")

            RoundSheetGrid(
                rounds: state.finishedInit,
                completed: state.gameInit,
                hitsPerRound: state.hitsPerSequence,
                maxHits: state.maxHits,
                columns: 5
            )

            Text("Score \(state.score)/\(state.putts > 0 ? state.putts : 0) · \(Int(state.percent))%")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(DgputtTheme.textMuted)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - JYLY: per distance

struct JylyDistancePage: View {
    @ObservedObject var game: JylyGame

    var body: some View {
        ScrollView {
            VStack(spacing: 5) {
                StatPageHeader(title: "PER DISTANCE")

                LazyVGrid(columns: distanceGridColumns, spacing: 5) {
                    ForEach(0..<6, id: \.self) { i in
                        let label = i < game.distances.count ? game.distances[i] : "\(i + 1)"
                        // Matches Flutter's indexing: distance i lives at i+1+5*dstIndex
                        let hits = game.hitsPerDst[i + 1 + 5 * game.dstIndex]
                        let putts = game.puttsPerDst[i + 1 + 5 * game.dstIndex]
                        let isCurrent = i == game.currentDstLabelIndex && !game.state.isFinished

                        DistanceCard(
                            label: label,
                            value: putts > 0 ? "\(hits)/\(putts)" : "–",
                            valueColor: putts > 0
                                ? ratioColor(hits: hits, putts: putts)
                                : DgputtTheme.textMuted,
                            isCurrent: isCurrent
                        )
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - JYLY: per round

struct JylyRoundsPage: View {
    @ObservedObject var game: JylyGame

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                StatPageHeader(title: "ROUNDS")

                RoundSheetGrid(
                    rounds: 20,
                    completed: game.gameInit,
                    hitsPerRound: game.hitsPerRound,
                    maxHits: game.maxHits,
                    columns: 5
                )

                Text(game.puttsLeft > 0
                     ? "\(game.puttsLeft) putts left"
                     : "Score \(game.score) · \(Int(game.percent))%")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
            }
            .padding(.horizontal, 6)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - Frøysa: per distance

struct FroysaDistancePage: View {
    @ObservedObject var game: FroysaGame

    var body: some View {
        ScrollView {
            VStack(spacing: 5) {
                StatPageHeader(title: "PER DISTANCE")

                LazyVGrid(columns: distanceGridColumns, spacing: 5) {
                    ForEach(FroysaGame.patternIndices, id: \.self) { dstIndex in
                        let label = dstIndex < game.distances.count
                            ? game.distances[dstIndex] : "\(dstIndex)"
                        let hits = game.hitsPerDst[dstIndex]
                        let putts = game.puttsPerDst[dstIndex]
                        let isCurrent = !game.state.isFinished
                            && FroysaGame.dstIndex(forRound: game.gameInit) == dstIndex

                        DistanceCard(
                            label: label,
                            value: putts > 0 ? "\(hits)/\(putts)" : "–",
                            valueColor: putts > 0
                                ? ratioColor(hits: hits, putts: putts)
                                : DgputtTheme.textMuted,
                            isCurrent: isCurrent
                        )
                    }
                }
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - Frøysa: per set

struct FroysaSetsPage: View {
    @ObservedObject var game: FroysaGame

    var body: some View {
        ScrollView {
            VStack(spacing: 5) {
                StatPageHeader(title: "SETS")

                LazyVGrid(columns: distanceGridColumns, spacing: 5) {
                    ForEach(0..<5, id: \.self) { set in
                        let complete = game.isSetComplete(set)
                        let hits = game.hits(inSet: set)
                        let isCurrent = set == game.currentSet && !game.state.isFinished

                        DistanceCard(
                            label: "Set \(set + 1)",
                            value: complete || hits > 0 || isCurrent ? "\(hits)/20" : "–",
                            valueColor: complete
                                ? ratioColor(hits: hits, putts: 20)
                                : DgputtTheme.textMuted,
                            isCurrent: isCurrent
                        )
                    }
                }

                Text(game.puttsLeft > 0
                     ? "\(game.puttsLeft) putts left"
                     : "Score \(game.score) · \(Int(game.percent))%")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 4)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - Hundred: pace toward 100 hits

/// Hundred's own pace page: progress toward 100 hits, with career avg/PB
/// shown as putt counts (lower is better) rather than bar markers.
struct HundredProgressPage: View {
    @ObservedObject var game: HundredGame
    let stats: RoundStats?

    private var matchedStats: RoundStats? {
        guard let stats, stats.statsKey == game.statsKey else { return nil }
        return stats
    }

    var body: some View {
        VStack(spacing: 7) {
            StatPageHeader(title: "PACE")

            VStack(spacing: 0) {
                Text("\(game.score)/100")
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(DgputtTheme.textPrimary)
                Text("\(game.putts) putts used")
                    .font(.system(size: 11, weight: .medium, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
            }

            PaceBar(score: game.score, projected: nil, maxScore: 100, avg: nil, pb: nil)
                .padding(.horizontal, 2)

            if let stats = matchedStats {
                Text(stats.pbScore > 0
                     ? "Avg \(Int(stats.avgScore.rounded())) putts · PB \(stats.pbScore) putts"
                     : "Avg \(Int(stats.avgScore.rounded())) putts")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
            } else {
                Text("Avg & PB sync from phone")
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted.opacity(0.7))
            }
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - Hundred: latest rounds

/// Rolling window of the latest rounds: the newest are always visible and
/// the oldest drop out, since a Hundred round has no fixed length.
struct HundredRoundsPage: View {
    @ObservedObject var game: HundredGame

    private let windowSize = 15

    var body: some View {
        let total = game.gameInit
        let start = max(0, total - windowSize)

        VStack(spacing: 6) {
            StatPageHeader(title: total > windowSize ? "ROUNDS \(start + 1)–\(total)" : "ROUNDS")

            if total == 0 {
                Text("No putts yet")
                    .font(.system(size: 11, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted)
                    .frame(maxHeight: .infinity)
            } else {
                let columns = Array(repeating: GridItem(.flexible(), spacing: 3), count: 5)
                LazyVGrid(columns: columns, spacing: 3) {
                    ForEach(start..<total, id: \.self) { i in
                        let hits = game.hitsPerRound[i]
                        let putts = game.puttsPerRoundList[i]
                        let ratio = putts > 0 ? Double(hits) / Double(putts) : 0

                        Text("\(hits)")
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(DgputtTheme.textPrimary)
                            .frame(maxWidth: .infinity, minHeight: 24)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(DgputtTheme.hit.opacity(0.15 + 0.55 * ratio))
                            )
                    }
                }
                Spacer(minLength: 0)
            }

            Text("\(game.score)/100 hits · \(game.putts) putts")
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundStyle(DgputtTheme.textMuted)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

// MARK: - Pace (all games)

/// Dedicated page mirroring the app's in-game progress bar: current score
/// and projected final score on a bar with career average and PB markers.
struct ProgressPage: View {
    let state: GameState
    let maxScore: Int
    let statsKey: String
    let stats: RoundStats?

    /// Stats only apply when they belong to the running game variant.
    private var matchedStats: RoundStats? {
        guard let stats, stats.statsKey == statsKey else { return nil }
        return stats
    }

    /// Final score at the current pace (nil before the first entry).
    private var projectedScore: Double? {
        guard state.gameInit > 0, !state.isFinished else { return nil }
        return Double(state.score) / Double(state.gameInit) * Double(state.finishedInit)
    }

    var body: some View {
        VStack(spacing: 7) {
            StatPageHeader(title: "PACE")

            VStack(spacing: 0) {
                Text("\(state.score)")
                    .font(.system(.title2, design: .rounded).weight(.heavy))
                    .foregroundStyle(DgputtTheme.textPrimary)
                if state.isFinished {
                    Text("Final score")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(DgputtTheme.hit)
                } else if let projected = projectedScore {
                    Text("On pace for \(Int(projected.rounded()))")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(DgputtTheme.yellow)
                } else {
                    Text("of max \(maxScore)")
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(DgputtTheme.textMuted)
                }
            }

            PaceBar(
                score: state.score,
                projected: projectedScore,
                maxScore: maxScore,
                avg: matchedStats?.avgScore,
                pb: matchedStats?.pbScore
            )
            .padding(.horizontal, 2)

            if let stats = matchedStats {
                HStack(spacing: 10) {
                    LegendDot(color: DgputtTheme.textMuted, label: "Avg \(Int(stats.avgScore.rounded()))")
                    if stats.pbScore > 0 {
                        LegendDot(color: DgputtTheme.yellow, label: "PB \(stats.pbScore)")
                    }
                }
            } else {
                Text("Avg & PB sync from phone")
                    .font(.system(size: 10, design: .rounded))
                    .foregroundStyle(DgputtTheme.textMuted.opacity(0.7))
            }
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .dgputtBackground()
    }
}

/// The bar itself: green fill = current score, faded fill = projected final
/// score, ticks for career average (muted) and PB (yellow).
struct PaceBar: View {
    let score: Int
    let projected: Double?
    let maxScore: Int
    let avg: Double?
    let pb: Int?

    private func fraction(_ value: Double) -> Double {
        guard maxScore > 0 else { return 0 }
        return min(max(value / Double(maxScore), 0), 1)
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(DgputtTheme.surfaceRaised)
                    .frame(height: 16)

                if let projected {
                    Capsule()
                        .fill(DgputtTheme.hit.opacity(0.25))
                        .frame(width: width * fraction(projected), height: 16)
                }

                if score > 0 {
                    Capsule()
                        .fill(DgputtTheme.hit)
                        .frame(width: max(width * fraction(Double(score)), 6), height: 16)
                }

                if let avg, avg > 0 {
                    marker(at: width * fraction(avg), in: width, color: DgputtTheme.textMuted)
                }
                if let pb, pb > 0 {
                    marker(at: width * fraction(Double(pb)), in: width, color: DgputtTheme.yellow)
                }
            }
            .frame(height: 20)
        }
        .frame(height: 20)
    }

    /// A vertical tick line at position x, clamped inside the bar.
    private func marker(at x: CGFloat, in width: CGFloat, color: Color) -> some View {
        RoundedRectangle(cornerRadius: 1)
            .fill(color)
            .frame(width: 2.5, height: 20)
            .offset(x: min(max(x - 1.25, 0), width - 2.5))
    }
}

/// Small colored dot + label used in the pace legend.
struct LegendDot: View {
    let color: Color
    let label: String

    var body: some View {
        HStack(spacing: 3) {
            Circle()
                .fill(color)
                .frame(width: 5, height: 5)
            Text(label)
                .font(.system(size: 10, weight: .medium, design: .rounded))
                .foregroundStyle(DgputtTheme.textMuted)
        }
    }
}

// MARK: - Shared components

struct StatPageHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundStyle(DgputtTheme.textMuted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }
}

/// The 2-column grid used by the per-distance pages, mirroring the
/// home screen's card grid.
let distanceGridColumns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 2)

/// A distance result card: hits (or "–") on top, the distance label below.
/// The current distance is highlighted.
struct DistanceCard: View {
    let label: String
    let value: String
    let valueColor: Color
    let isCurrent: Bool

    var body: some View {
        VStack(spacing: 1) {
            Text(value)
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundStyle(valueColor)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(label)
                .font(.system(size: 11, weight: isCurrent ? .bold : .medium, design: .rounded))
                .foregroundStyle(isCurrent ? DgputtTheme.yellow : DgputtTheme.textMuted)
        }
        .frame(maxWidth: .infinity, minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(DgputtTheme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(isCurrent ? DgputtTheme.yellow.opacity(0.7) : .clear, lineWidth: 1)
        )
    }
}

/// Compact grid of round cells: completed rounds show hits, the current
/// round is highlighted, upcoming rounds are dimmed.
struct RoundSheetGrid: View {
    let rounds: Int
    let completed: Int
    let hitsPerRound: [Int]
    let maxHits: Int
    let columns: Int

    var body: some View {
        let grid = Array(repeating: GridItem(.flexible(), spacing: 3), count: columns)

        LazyVGrid(columns: grid, spacing: 3) {
            ForEach(0..<rounds, id: \.self) { i in
                cell(for: i)
            }
        }
    }

    @ViewBuilder
    private func cell(for i: Int) -> some View {
        let isDone = i < completed
        let isCurrent = i == completed
        let hits = isDone && i < hitsPerRound.count ? hitsPerRound[i] : 0
        let ratio = maxHits > 0 ? Double(hits) / Double(maxHits) : 0

        Text(isDone ? "\(hits)" : "·")
            .font(.system(size: 13, weight: .semibold, design: .rounded))
            .foregroundStyle(isDone ? DgputtTheme.textPrimary : DgputtTheme.textMuted)
            .frame(maxWidth: .infinity, minHeight: 24)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isDone
                          ? DgputtTheme.hit.opacity(0.15 + 0.55 * ratio)
                          : DgputtTheme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isCurrent ? DgputtTheme.yellow : .clear, lineWidth: 1)
            )
    }
}

/// Shared color scale for hit ratios.
func ratioColor(hits: Int, putts: Int) -> Color {
    let ratio = putts > 0 ? Double(hits) / Double(putts) : 0
    if ratio >= 0.8 { return DgputtTheme.hit }
    if ratio >= 0.5 { return DgputtTheme.textPrimary }
    return DgputtTheme.miss
}
