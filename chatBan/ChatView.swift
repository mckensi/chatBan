import SwiftUI

public struct ChatView: View {
    @ObservedObject var viewModel: ChatViewModel

    public init(viewModel: ChatViewModel) {
        self.viewModel = viewModel
    }

    public var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 12) {
                    ForEach(viewModel.messages) { msg in
                        switch msg.kind {
                        case .text(let text):
                            HStack {
                                if msg.sender == .system {
                                    Text(text)
                                        .padding(10)
                                        .background(Color.secondary.opacity(0.1))
                                        .cornerRadius(8)
                                    Spacer()
                                } else {
                                    Spacer()
                                    Text(text)
                                        .padding(10)
                                        .background(Color.accentColor.opacity(0.2))
                                        .cornerRadius(8)
                                }
                            }

                        case .snapshot(let kind, let value):
                            VStack(alignment: .leading, spacing: 8) {
                                if let renderer = viewModel.renderer(for: kind),
                                   let snapshotRenderer = rendererAsSnapshot(renderer: renderer) {
                                    snapshotRenderer(kind, value)
                                } else {
                                    Text("No se puede renderizar snapshot.")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }

                    if let kind = viewModel.currentPrompt,
                       let renderer = viewModel.rendererForCurrentPrompt() {
                        renderer
                            .makeView(kind: kind) { value in
                                viewModel.submit(value)
                            }
                            .padding(.top, 8)
                    } else {
                        Text("No hay más preguntas.")
                            .foregroundStyle(.secondary)
                            .padding(.top, 8)
                    }
                }
                .padding()
            }
        }
        .navigationTitle("Chat")
    }

    private func rendererAsSnapshot(renderer: AnyPromptRenderer) -> ((PromptKind, AnyHashable) -> AnyView)? {
        return { kind, anyValue in
            switch PromptCaseKey(kind: kind) {
            case .multipleChoice:
                let r = MultipleChoiceRenderer()
                return AnyView(r.makeSnapshot(kind: kind, submittedValue: anyValue.base))
            case .date:
                let r = DatePickerRenderer()
                return AnyView(r.makeSnapshot(kind: kind, submittedValue: anyValue.base))
            case .textInput:
                let r = TextInputRenderer()
                return AnyView(r.makeSnapshot(kind: kind, submittedValue: anyValue.base))
            }
        }
    }
}
