import SwiftUI

// MARK: - Optional snapshot rendering support
public protocol PromptSnapshotRenderable {
    associatedtype SnapshotBody: View
    // Render a non-interactive snapshot of a prompt given the original kind and the submitted value
    func makeSnapshot(kind: PromptKind, submittedValue: Any) -> SnapshotBody
}

// MARK: - MultipleChoiceRenderer
public struct MultipleChoiceRenderer: PromptRenderer, PromptSnapshotRenderable {
    public init() {}

    public func makeView(kind: PromptKind, submit: @escaping (Any) -> Void) -> some View {
        guard case let .multipleChoice(choices, allowsMultiple, layout, _) = kind else {
            return AnyView(Text("Renderer inválido para MultipleChoice"))
        }

        return AnyView(
            MultipleChoiceView(
                choices: choices,
                allowsMultiple: allowsMultiple,
                layout: layout,
                onSubmit: submit,
                readonly: false,
                preselected: []
            )
        )
    }

    // Snapshot: render the same UI, disabled, with the submitted selection applied.
    public func makeSnapshot(kind: PromptKind, submittedValue: Any) -> some View {
        guard case let .multipleChoice(choices, allowsMultiple, layout, _) = kind else {
            return AnyView(Text("Renderer inválido para MultipleChoice"))
        }

        let preselected: Set<UUID> = {
            if allowsMultiple, let set = submittedValue as? Set<UUID> {
                return set
            } else if let single = submittedValue as? UUID {
                return [single]
            } else {
                return []
            }
        }()

        return AnyView(
            MultipleChoiceView(
                choices: choices,
                allowsMultiple: allowsMultiple,
                layout: layout,
                onSubmit: { _ in },
                readonly: true,
                preselected: preselected
            )
        )
    }

    struct MultipleChoiceView: View {
        let choices: [Choice]
        let allowsMultiple: Bool
        let layout: MultipleChoiceLayout
        let onSubmit: (Any) -> Void
        let readonly: Bool
        let preselected: Set<UUID>

        @State private var selected: Set<UUID> = []

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                switch layout {
                case .list:
                    VStack(spacing: 8) {
                        ForEach(choices, id: \.id) { choice in
                            let isOn = selected.contains(choice.id)
                            HStack {
                                Text(choice.title)
                                    .foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(isOn ? Color.accentColor : .secondary)
                            }
                            .contentShape(Rectangle())
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .background(
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(isOn ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.08))
                            )
                            .onTapGesture {
                                guard !readonly else { return }
                                toggle(choice.id)
                            }
                        }
                    }

                case .grid(let columns):
                    let gridItems = Array(repeating: GridItem(.flexible(), spacing: 12), count: max(1, columns))
                    LazyVGrid(columns: gridItems, spacing: 12) {
                        ForEach(choices, id: \.id) { choice in
                            let isOn = selected.contains(choice.id)
                            VStack(spacing: 8) {
                                if let icon = choice.icon {
                                    Image(systemName: icon)
                                        .font(.system(size: 28, weight: .semibold))
                                        .foregroundStyle(isOn ? Color.accentColor : Color.primary)
                                }
                                Text(choice.title)
                                    .font(.subheadline)
                                    .multilineTextAlignment(.center)
                                    .foregroundStyle(.primary)
                            }
                            .frame(maxWidth: .infinity, minHeight: 72)
                            .padding(12)
                            .background(
                                RoundedRectangle(cornerRadius: 12)
                                    .fill(isOn ? Color.accentColor.opacity(0.18) : Color.secondary.opacity(0.1))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12)
                                    .stroke(isOn ? Color.accentColor : Color.clear, lineWidth: 1)
                            )
                            .contentShape(Rectangle())
                            .onTapGesture {
                                guard !readonly else { return }
                                toggle(choice.id)
                            }
                        }
                    }
                }

                if !readonly {
                    Button(allowsMultiple ? "Confirmar selección" : "Enviar") {
                        if allowsMultiple {
                            onSubmit(selected)
                        } else if let first = selected.first {
                            onSubmit(first)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(!allowsMultiple && selected.isEmpty)
                }
            }
            .padding(.vertical, 8)
            .onAppear {
                if !preselected.isEmpty {
                    selected = preselected
                }
            }
        }

        private func toggle(_ id: UUID) {
            if allowsMultiple {
                if selected.contains(id) {
                    selected.remove(id)
                } else {
                    selected.insert(id)
                }
            } else {
                if selected.contains(id) {
                    selected.removeAll()
                } else {
                    selected = [id]
                }
            }
        }
    }
}

// MARK: - DatePickerRenderer
public struct DatePickerRenderer: PromptRenderer, PromptSnapshotRenderable {
    public init() {}

    public func makeView(kind: PromptKind, submit: @escaping (Any) -> Void) -> some View {
        guard case let .date(range) = kind else {
            return AnyView(Text("Renderer inválido para Date"))
        }

        return AnyView(DatePickerView(range: range, onSubmit: submit, readonly: false, preselected: nil))
    }

    public func makeSnapshot(kind: PromptKind, submittedValue: Any) -> some View {
        guard case let .date(range) = kind else {
            return AnyView(Text("Renderer inválido para Date"))
        }
        let value = (submittedValue as? Date)
        return AnyView(DatePickerView(range: range, onSubmit: { _ in }, readonly: true, preselected: value))
    }

    struct DatePickerView: View {
        let range: ClosedRange<Date>?
        let onSubmit: (Any) -> Void
        let readonly: Bool
        let preselected: Date?

        @State private var date: Date = Date()

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                if let range {
                    DatePicker("Selecciona fecha", selection: $date, in: range, displayedComponents: .date)
                        .disabled(readonly)
                } else {
                    DatePicker("Selecciona fecha", selection: $date, displayedComponents: .date)
                        .disabled(readonly)
                }
                if !readonly {
                    Button("Enviar") {
                        onSubmit(date)
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(.vertical, 8)
            .onAppear {
                if let preselected { date = preselected }
            }
        }
    }
}

// MARK: - TextInputRenderer
public struct TextInputRenderer: PromptRenderer, PromptSnapshotRenderable {
    public init() {}

    public func makeView(kind: PromptKind, submit: @escaping (Any) -> Void) -> some View {
        guard case let .textInput(placeholder, keyboard) = kind else {
            return AnyView(Text("Renderer inválido para TextInput"))
        }

        return AnyView(TextInputView(placeholder: placeholder, keyboard: keyboard, onSubmit: submit, readonly: false, prefilled: nil))
    }

    public func makeSnapshot(kind: PromptKind, submittedValue: Any) -> some View {
        guard case let .textInput(placeholder, keyboard) = kind else {
            return AnyView(Text("Renderer inválido para TextInput"))
        }
        let text = (submittedValue as? String) ?? ""
        return AnyView(TextInputView(placeholder: placeholder, keyboard: keyboard, onSubmit: { _ in }, readonly: true, prefilled: text))
    }

    struct TextInputView: View {
        let placeholder: String?
        let keyboard: TextKeyboardType
        let onSubmit: (Any) -> Void
        let readonly: Bool
        let prefilled: String?

        @State private var text: String = ""

        var body: some View {
            VStack(alignment: .leading, spacing: 12) {
                TextField(placeholder ?? "Escribe aquí…", text: $text)
                    .textFieldStyle(.roundedBorder)
                    .keyboardType(mapKeyboard(keyboard))
                    .disabled(readonly)

                if !readonly {
                    Button("Enviar") {
                        onSubmit(text)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(.vertical, 8)
            .onAppear {
                if let prefilled { text = prefilled }
            }
        }

        private func mapKeyboard(_ type: TextKeyboardType) -> UIKeyboardType {
            switch type {
            case .default: return .default
            case .email: return .emailAddress
            case .numberPad: return .numberPad
            }
        }
    }
}
