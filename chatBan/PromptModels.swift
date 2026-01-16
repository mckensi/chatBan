import Foundation

// Tipos auxiliares para PromptKind
public enum MultipleChoiceLayout: Hashable {
    case list
    case grid(columns: Int)
}

public enum TextKeyboardType: Hashable {
    case `default`
    case email
    case numberPad
}

public struct Choice: Identifiable, Hashable {
    public let id: UUID
    public let title: String
    public let icon: String? // SF Symbol opcional para mostrar en el grid

    public init(id: UUID = UUID(), title: String, icon: String? = nil) {
        self.id = id
        self.title = title
        self.icon = icon
    }
}

// El "kind" de prompt que se usará como clave en el registry
public enum PromptKind: Hashable {
    case multipleChoice(choices: [Choice], allowsMultiple: Bool, layout: MultipleChoiceLayout, persistInTimeline: Bool)
    case date(range: ClosedRange<Date>?)
    case textInput(placeholder: String?, keyboard: TextKeyboardType)
}
