import SwiftUI

/// The original on the left and the result on the right, with the differences marked.
struct ComparisonView: View {
    let original: String
    let enhanced: String

    @State private var comparison: TextComparison?

    var body: some View {
        ScrollView {
            HStack(alignment: .top, spacing: 0) {
                column(comparison?.original ?? [.init(text: original, isChanged: false)], color: .red, isStruck: true)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("原始提示詞：\(original)")
                Divider()
                column(comparison?.enhanced ?? [.init(text: enhanced, isChanged: false)], color: .green, isStruck: false)
                    .accessibilityLabel("優化結果：\(enhanced)")
            }
        }
        .frame(maxHeight: 340)
        .task(id: [original, enhanced]) {
            comparison = await Task.detached { [original, enhanced] in
                TextComparison(original: original, enhanced: enhanced)
            }.value
        }
    }

    private func column(_ runs: [TextComparison.Run], color: Color, isStruck: Bool) -> some View {
        var text = AttributedString()
        for run in runs {
            var part = AttributedString(run.text)
            if run.isChanged {
                part.backgroundColor = color.opacity(0.18)
                if isStruck { part.strikethroughStyle = .single }
            }
            text += part
        }
        return Text(text)
            .font(.system(size: 14))
            .lineSpacing(4)
            .textSelection(.enabled)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .padding(.horizontal, 22)
            .padding(.vertical, 16)
    }
}
