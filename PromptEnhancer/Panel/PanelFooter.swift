import SwiftUI

struct PanelFooter: View {
    let model: EnhancerModel
    let openSettings: () -> Void

    @State private var confirmsClearing = false

    var body: some View {
        HStack(spacing: 2) {
            if model.showsHistory {
                historyActions
            } else {
                modes
            }
            Spacer(minLength: 8)
            if model.hasOutput, !model.phase.isRunning, !model.showsHistory {
                IconButton("比較", symbol: "square.split.2x1", keys: "⌘D", isOn: model.showsComparison) { model.perform(.toggleComparison) }
                IconButton("重新優化", symbol: "arrow.clockwise", keys: "⌘R", action: model.run)
            }
            IconButton("歷史紀錄", symbol: "clock", keys: "⌘Y", isOn: model.showsHistory) { model.perform(.toggleHistory) }
            IconButton("設定", symbol: "gearshape", keys: "⌘,", action: openSettings)
            if model.hasOutput, !model.phase.isRunning, !model.showsHistory {
                copyButton.padding(.leading, 8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .padding(.top, 4)
        .onChange(of: model.showsHistory) { confirmsClearing = false }
    }

    private var modes: some View {
        ForEach(Array(EnhanceMode.allCases.enumerated()), id: \.element) { index, mode in
            let isSelected = model.mode == mode
            Button(mode.title) { model.mode = mode }
                .buttonStyle(.plain)
                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .padding(.horizontal, 11)
                .frame(height: 28)
                .background(isSelected ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .capsule)
                .contentShape(.capsule)
                .help("\(mode.summary)  ⌘\(index + 1)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
        }
    }

    @ViewBuilder
    private var historyActions: some View {
        if !model.history.items.isEmpty {
            // Asked in place: a separate dialog would take the focus and close the panel.
            Button(confirmsClearing ? "確定清除全部？" : "清除紀錄") {
                if confirmsClearing { model.clearHistory() }
                confirmsClearing.toggle()
            }
            .buttonStyle(.plain)
            .font(.system(size: 13))
            .foregroundStyle(confirmsClearing ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 11)
            .frame(height: 28)
            .contentShape(.capsule)
        }
    }

    private var copyButton: some View {
        Button(action: model.copyResult) {
            Label(model.justCopied ? "已複製" : "複製", systemImage: model.justCopied ? "checkmark" : "doc.on.doc")
                .contentTransition(.symbolEffect(.replace))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .frame(height: 28)
                .background(.tint, in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .help("複製  ⌘C")
        .accessibilityIdentifier("copy")
    }
}

private struct IconButton: View {
    let title: String
    let symbol: String
    let keys: String
    let isOn: Bool
    let action: () -> Void

    @State private var isHovered = false

    init(_ title: String, symbol: String, keys: String, isOn: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.symbol = symbol
        self.keys = keys
        self.isOn = isOn
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 14))
                .foregroundStyle(isOn || isHovered ? .primary : .secondary)
                .frame(width: 30, height: 28)
                .background(isOn ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .capsule)
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help("\(title)  \(keys)")
        .accessibilityLabel(title)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
