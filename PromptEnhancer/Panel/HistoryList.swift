import SwiftUI

struct HistoryList: View {
    let model: EnhancerModel

    var body: some View {
        if model.history.items.isEmpty {
            Text("還沒有紀錄")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 2) {
                        ForEach(Array(model.history.items.enumerated()), id: \.element.id) { index, item in
                            row(item, isSelected: index == model.selectedHistoryIndex)
                        }
                    }
                    .padding(8)
                }
                .frame(maxHeight: 340)
                .onChange(of: model.selectedHistoryIndex) { _, index in
                    guard model.history.items.indices.contains(index) else { return }
                    proxy.scrollTo(model.history.items[index].id)
                }
            }
        }
    }

    private func row(_ item: HistoryItem, isSelected: Bool) -> some View {
        Button { model.restore(item) } label: {
            HStack(spacing: 16) {
                Text(item.original.firstLine(limit: 120))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text(item.date, format: .relative(presentation: .named))
                    .foregroundStyle(.tertiary)
                    .monospacedDigit()
            }
            .font(.system(size: 14))
            .padding(.horizontal, 14)
            .frame(height: 38)
            .background(isSelected ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 18, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
