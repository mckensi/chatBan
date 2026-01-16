import Foundation

public enum ChatMessageKind: Hashable {
    case text(String) // sistema o usuario como texto
    case snapshot(kind: PromptKind, value: AnyHashable) // snapshot no interactivo
}

public struct ChatMessage: Identifiable, Hashable {
    public enum Sender: Hashable {
        case user
        case system
        case bot // para snapshots u otros mensajes “del chat”
    }

    public let id: UUID
    public let sender: Sender
    public let kind: ChatMessageKind
    public let timestamp: Date

    public init(id: UUID = UUID(), sender: Sender, kind: ChatMessageKind, timestamp: Date = Date()) {
        self.id = id
        self.sender = sender
        self.kind = kind
        self.timestamp = timestamp
    }

    // Compatibilidad: acceso rápido al texto
    public var text: String {
        switch kind {
        case .text(let t): return t
        case .snapshot: return ""
        }
    }
}

