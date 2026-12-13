import SwiftUI

/// Tag picker for the active round, mirroring the phone app's tag sheet:
/// tags grouped by category, tap to toggle. Selections are kept on the
/// GameManager and saved with the round.
struct TagPickerView: View {
    let tags: [WatchTag]
    @EnvironmentObject var gameManager: GameManager
    @Environment(\.dismiss) private var dismiss

    private var groupedTags: [(category: String, tags: [WatchTag])] {
        Dictionary(grouping: tags, by: { $0.category })
            .sorted { $0.key < $1.key }
            .map { (category: $0.key, tags: $0.value) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(groupedTags, id: \.category) { group in
                    Text(group.category.uppercased())
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundStyle(DgputtTheme.textMuted)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                        .padding(.top, 4)

                    let columns = Array(repeating: GridItem(.flexible(), spacing: 5), count: 2)
                    LazyVGrid(columns: columns, spacing: 5) {
                        ForEach(group.tags) { tag in
                            tagChip(tag)
                        }
                    }
                }

                Button {
                    dismiss()
                } label: {
                    Text("Done")
                }
                .buttonStyle(ScoreButtonStyle(fill: DgputtTheme.yellow, foreground: DgputtTheme.onYellow))
                .padding(.top, 6)
            }
            .padding(.horizontal, 4)
        }
        .navigationTitle("Tags")
        .dgputtBackground()
    }

    @ViewBuilder
    private func tagChip(_ tag: WatchTag) -> some View {
        let isSelected = gameManager.chosenTags.contains(tag.title)

        Button {
            gameManager.toggleTag(tag.title)
        } label: {
            Text(tag.title)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .minimumScaleFactor(0.7)
                .lineLimit(1)
                .frame(maxWidth: .infinity, minHeight: 30)
                .foregroundStyle(isSelected ? DgputtTheme.onYellow : DgputtTheme.textPrimary)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(isSelected ? DgputtTheme.yellow : DgputtTheme.surface)
                )
        }
        .buttonStyle(.plain)
    }
}
