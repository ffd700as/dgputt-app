import SwiftUI
import WidgetKit

/// Smart Stack / complication widget for the dgputt watch app.
///
/// A simple shortcut into the app: the dgputt logo and "Start a practice
/// round". More widgets (last round, JYLY rating, …) can be added to the
/// bundle later.

struct StaticEntry: TimelineEntry {
    let date: Date
}

struct StaticProvider: TimelineProvider {
    func placeholder(in context: Context) -> StaticEntry {
        StaticEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (StaticEntry) -> Void) {
        completion(StaticEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<StaticEntry>) -> Void) {
        completion(Timeline(entries: [StaticEntry(date: .now)], policy: .never))
    }
}

struct DgputtWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.widgetRenderingMode) private var renderingMode
    let entry: StaticEntry

    private let brandYellow = Color(red: 1.0, green: 215.0 / 255.0, blue: 0.0)

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                rectangular
            case .accessoryInline:
                Text("dgputt")
            default:
                markBadge
            }
        }
        .containerBackground(for: .widget) { Color.black }
    }

    private var rectangular: some View {
        HStack(spacing: 7) {
            if renderingMode == .fullColor {
                // Smart Stack: the real logo
                Image("DgpLogo")
                    .resizable()
                    .scaledToFit()
                    .clipShape(Circle())
                    .frame(width: 30, height: 30)
            } else {
                markBadge
                    .frame(width: 30, height: 30)
            }

            Text("Start a practice round")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.75)
                .lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The "putt" mark as text on the standard complication background.
    /// Text is vector content that every face renders and tints natively,
    /// unlike images, which get desaturated on tinted faces. Brand yellow
    /// (#FFD700) shows wherever the face allows custom colors; tinted
    /// faces recolor it to their own accent, like all native complications.
    private var markBadge: some View {
        ZStack {
            AccessoryWidgetBackground()
            Text("putt")
                .font(.system(size: 13, weight: .heavy, design: .rounded))
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(.horizontal, 3)
                .foregroundStyle(brandYellow)
                .widgetAccentable()
        }
    }
}

struct DgputtWidget: Widget {
    let kind = "DgputtStartRoundWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: StaticProvider()) { entry in
            DgputtWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Start a practice round")
        .description("Opens dgputt on your watch, ready to putt.")
        .supportedFamilies([
            .accessoryRectangular,
            .accessoryCircular,
            .accessoryInline,
            .accessoryCorner,
        ])
    }
}

@main
struct DgputtWidgetBundle: WidgetBundle {
    var body: some Widget {
        DgputtWidget()
    }
}
