import SwiftUI

struct PanelView: View {
    static let width: CGFloat = 680
    /// Clear space around the glass that holds its shadow.
    static let margin: CGFloat = 48
    private static let shape = RoundedRectangle(cornerRadius: 26, style: .continuous)

    @Bindable var model: EnhancerModel
    let focus: PanelFocus
    let openSettings: () -> Void
    let heightChanged: (CGFloat) -> Void

    @Environment(\.accessibilityReduceMotion) private var reducesMotion

    var body: some View {
        content
            .fixedSize(horizontal: false, vertical: true)
            .onGeometryChange(for: CGFloat.self, of: \.size.height) { heightChanged($0) }
            .frame(width: Self.width)
            .frame(maxHeight: .infinity, alignment: .top)
            .clipShape(Self.shape)
            .glassEffect(.regular, in: Self.shape)
            .background(GlassShadow(shape: Self.shape))
            .padding(Self.margin)
            .animation(reducesMotion ? nil : .easeOut(duration: 0.18), value: model.phase)
            .animation(reducesMotion ? nil : .easeOut(duration: 0.18), value: model.showsComparison)
            .ignoresSafeArea()
    }

    private var content: some View {
        VStack(spacing: 0) {
            inputRow
            if model.showsHistory {
                section { HistoryList(model: model) }
            } else {
                if model.hasOutput { section { result } }
                if case .failed(let error) = model.phase { section { ErrorRow(error: error, retry: model.run, openSettings: openSettings) } }
            }
            PanelFooter(model: model, openSettings: openSettings)
        }
    }

    private func section(@ViewBuilder _ view: () -> some View) -> some View {
        VStack(spacing: 0) {
            Divider().opacity(0.6)
            view()
        }
        .transition(.opacity)
    }

    private var inputRow: some View {
        HStack(alignment: .top, spacing: 12) {
            PromptTextView(
                text: $model.input,
                label: "原始提示詞",
                placeholder: "輸入或貼上提示詞",
                fontSize: 19,
                maxHeight: 150,
                field: .input,
                focus: focus,
                onSubmit: model.run
            )
            RunButton(model: model)
        }
        .padding(.init(top: 20, leading: 22, bottom: 14, trailing: 16))
    }

    @ViewBuilder
    private var result: some View {
        if model.showsComparison {
            ComparisonView(original: model.comparedInput, enhanced: model.output)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                PromptTextView(
                    text: $model.output,
                    label: "優化結果",
                    fontSize: 15,
                    maxHeight: 320,
                    isEditable: !model.phase.isRunning,
                    field: .output,
                    focus: focus
                )
                if !model.questions.isEmpty, !model.phase.isRunning {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(model.questions, id: \.self) { question in
                            Label(question, systemImage: "questionmark.circle")
                        }
                    }
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("補充後再優化一次，結果會更準確")
                }
            }
            .padding(.init(top: 16, leading: 22, bottom: 14, trailing: 22))
        }
    }
}

/// The window's own shadow lags behind while the glass changes size, so the panel draws one that moves with it.
/// The area under the glass is cut out, because the glass would pick it up as a dark tint.
private struct GlassShadow: View {
    let shape: RoundedRectangle

    var body: some View {
        shape
            .fill(.black)
            .shadow(color: .black.opacity(0.28), radius: 20, y: 10)
            .mask {
                Rectangle()
                    .padding(-PanelView.margin)
                    .overlay { shape.blendMode(.destinationOut) }
                    .compositingGroup()
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct RunButton: View {
    let model: EnhancerModel

    var body: some View {
        Button {
            model.phase.isRunning ? model.stop() : model.run()
        } label: {
            ZStack {
                if model.phase.isRunning {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(model.canRun ? AnyShapeStyle(.white) : AnyShapeStyle(.tertiary))
                        .frame(width: 26, height: 26)
                        .background(model.canRun ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), in: .circle)
                }
            }
            .frame(width: 28, height: 28)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(!model.canRun && !model.phase.isRunning)
        .help(model.phase.isRunning ? "停止  ⌘." : "優化  ↩")
        .accessibilityLabel(model.phase.isRunning ? "優化中，按下停止" : "優化")
    }
}

private struct ErrorRow: View {
    let error: AIError
    let retry: () -> Void
    let openSettings: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
                .accessibilityHidden(true)
            Text(error.message)
                .lineLimit(4)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityIdentifier("error")
            if error.needsSettings {
                Button("開啟設定", action: openSettings)
            } else {
                Button("重試", action: retry)
            }
        }
        .padding(.horizontal, 22)
        .padding(.vertical, 14)
    }
}
