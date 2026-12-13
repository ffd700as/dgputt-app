import SwiftUI

/// Central design tokens for the dgputt watch app.
/// Mirrors the Flutter app's dark-mode palette so the watch feels on-brand.
enum DgputtTheme {
    // Brand
    static let yellow        = Color(hex: 0xFDD700)
    static let onYellow      = Color(hex: 0x101010)

    // Dark surfaces (from the Flutter dark theme)
    static let background    = Color(hex: 0x121212)
    static let surface       = Color(hex: 0x1E1E1E)
    static let surfaceRaised = Color(hex: 0x2A2A2A)

    // Text
    static let textPrimary   = Color(hex: 0xF5F5F5)
    static let textMuted     = Color(hex: 0xB0B0B0)

    // Semantic
    static let hit           = Color(hex: 0x009E73)
    static let miss          = Color(hex: 0xCC3311)
    static let warning       = Color(hex: 0xFF9900)

    // Game accents (dark-mode variants from the Flutter app's game colors)
    static let stormputt     = Color(hex: 0x778DA5)
    static let twenty        = Color(hex: 0xFB7232)
    static let fifty         = Color(hex: 0xE87B86)
    static let jyly          = Color(hex: 0x8A8A8A)
    static let froysa        = Color(hex: 0xFFC14E)
    static let hundred       = Color(hex: 0x7DDA91)
}

extension Color {
    /// Create a color from a 0xRRGGBB integer.
    init(hex: UInt) {
        self.init(
            red:   Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue:  Double(hex & 0xFF) / 255.0
        )
    }
}

// MARK: - Reusable components

/// A labelled statistic in a compact card.
struct StatTile: View {
    let label: String
    let value: String
    var accent: Color = DgputtTheme.textPrimary

    var body: some View {
        VStack(spacing: 1) {
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold, design: .rounded))
                .foregroundStyle(DgputtTheme.textMuted)
            Text(value)
                .font(.system(.title3, design: .rounded).weight(.bold))
                .foregroundStyle(accent)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(DgputtTheme.surface)
        )
    }
}

/// Thin bar showing station completion + per-station hit quality.
struct StationProgressBar: View {
    let total: Int
    let current: Int
    let hitsPerStation: [Int]
    let maxHits: Int

    var body: some View {
        // Tighter spacing when there are many segments (e.g. JYLY's 20 rounds)
        HStack(spacing: total > 10 ? 1.5 : 3) {
            ForEach(0..<max(total, 1), id: \.self) { i in
                Capsule()
                    .fill(color(for: i))
                    .frame(height: 4)
            }
        }
    }

    private func color(for i: Int) -> Color {
        if i < current {
            let hits = i < hitsPerStation.count ? hitsPerStation[i] : 0
            let ratio = maxHits > 0 ? Double(hits) / Double(maxHits) : 0
            return DgputtTheme.hit.opacity(0.3 + 0.7 * ratio)
        } else if i == current {
            return DgputtTheme.yellow
        } else {
            return DgputtTheme.textMuted.opacity(0.22)
        }
    }
}

/// Thin bar showing progress toward a hit target (open-ended games).
struct HitsProgressBar: View {
    let hits: Int
    let target: Int

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(DgputtTheme.textMuted.opacity(0.22))
                if hits > 0 {
                    Capsule()
                        .fill(DgputtTheme.hit)
                        .frame(width: max(geo.size.width * min(Double(hits) / Double(max(target, 1)), 1), 4))
                }
            }
        }
        .frame(height: 4)
    }
}

/// Tactile score-button look with press feedback.
struct ScoreButtonStyle: ButtonStyle {
    let fill: Color
    let foreground: Color

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.title3, design: .rounded).weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 42)
            .foregroundStyle(foreground)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(fill)
            )
            .scaleEffect(configuration.isPressed ? 0.93 : 1)
            .opacity(configuration.isPressed ? 0.75 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension View {
    /// Apply the app's dark background edge-to-edge.
    func dgputtBackground() -> some View {
        ZStack {
            DgputtTheme.background.ignoresSafeArea()
            self
        }
    }
}