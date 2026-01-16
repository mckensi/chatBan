import Foundation
import Combine

@MainActor
public final class ChatViewModel: ObservableObject {
    @Published public private(set) var messages: [ChatMessage] = []
    @Published public private(set) var currentPrompt: PromptKind?

    private var engine: ChatEngine
    private let registry: PromptRendererRegistry

    public init(engine: ChatEngine, registry: PromptRendererRegistry) {
        self.engine = engine
        self.registry = registry
        start()
    }

    private func start() {
        let result = engine.start()
        if let text = result.systemMessage {
            messages.append(ChatMessage(sender: .system, kind: .text(text)))
        }

        // Drenar mensajes intermedios (para steps tipo "message")
        for m in engine.drainIntermediateMessages() {
            messages.append(ChatMessage(sender: .system, kind: .text(m)))
        }

        currentPrompt = result.prompt
    }

    public func submit(_ value: Any) {
        // 1) Si NO va a persistir como snapshot, agregamos la burbuja de usuario
        if let kind = currentPrompt, !shouldPersist(kind: kind) {
            let userText = Self.describeUserValue(value, context: currentPrompt)
            if let userText, !userText.isEmpty {
                messages.append(ChatMessage(sender: .user, kind: .text(userText)))
            }
        }

        // 2) Si el prompt debe persistir en el timeline como snapshot, lo agregamos
        if let kind = currentPrompt, shouldPersist(kind: kind) {
            if let hashableValue = toAnyHashable(value, for: kind) {
                messages.append(ChatMessage(sender: .bot, kind: .snapshot(kind: kind, value: hashableValue)))
            }
        }

        // 3) Pasar la respuesta al engine y actualizar estado
        let result = engine.handleResponse(value)

        // Drenar mensajes intermedios (para steps tipo "message")
        for m in engine.drainIntermediateMessages() {
            messages.append(ChatMessage(sender: .system, kind: .text(m)))
        }

        if let text = result.systemMessage {
            messages.append(ChatMessage(sender: .system, kind: .text(text)))
        }
        currentPrompt = result.prompt
    }

    public func rendererForCurrentPrompt() -> AnyPromptRenderer? {
        guard let kind = currentPrompt else { return nil }
        return registry.resolve(kind: kind)
    }

    public func renderer(for kind: PromptKind) -> AnyPromptRenderer? {
        registry.resolve(kind: kind)
    }

    // MARK: - Helpers

    private func shouldPersist(kind: PromptKind) -> Bool {
        switch kind {
        case .multipleChoice(_, _, let layout, let persist):
            switch layout {
            case .grid:
                return true
            case .list:
                return persist
            }
        case .date:
            return false
        case .textInput:
            return false
        }
    }

    private func toAnyHashable(_ value: Any, for kind: PromptKind) -> AnyHashable? {
        switch kind {
        case .multipleChoice(_, let allowsMultiple, _, _):
            if allowsMultiple, let set = value as? Set<UUID> { return AnyHashable(set) }
            if let id = value as? UUID { return AnyHashable(id) }
            return nil
        case .date:
            if let date = value as? Date { return AnyHashable(date.timeIntervalSince1970) }
            return nil
        case .textInput:
            if let s = value as? String { return AnyHashable(s) }
            return nil
        }
    }

    private static func describeUserValue(_ value: Any, context: PromptKind?) -> String? {
        switch context {
        case .textInput:
            return value as? String

        case .multipleChoice(let choices, let allowsMultiple, _, _):
            let titleFor: (UUID) -> String = { id in
                choices.first(where: { $0.id == id })?.title ?? "Seleccionado"
            }
            if allowsMultiple, let set = value as? Set<UUID> {
                let titles = set.map(titleFor).joined(separator: ", ")
                return titles.isEmpty ? nil : titles
            } else if let id = value as? UUID {
                return titleFor(id)
            } else {
                return nil
            }

        case .date:
            if let date = value as? Date {
                let df = DateFormatter()
                df.dateStyle = .medium
                return df.string(from: date)
            }
            return nil

        case .none:
            if let s = value as? String { return s }
            if let date = value as? Date {
                let df = DateFormatter()
                df.dateStyle = .medium
                return df.string(from: date)
            }
            if let id = value as? UUID { return id.uuidString }
            if let set = value as? Set<UUID> {
                return set.map { $0.uuidString }.joined(separator: ", ")
            }
            return nil
        }
    }
}
