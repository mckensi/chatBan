import Foundation
import SwiftUI

// Protocolo que deben implementar los renderers de cada prompt
public protocol PromptRenderer {
    associatedtype Body: View
    func makeView(kind: PromptKind, submit: @escaping (Any) -> Void) -> Body
}

// Type eraser para poder guardar renderers heterogéneos en el registry
public struct AnyPromptRenderer {
    private let _make: (PromptKind, @escaping (Any) -> Void) -> AnyView

    public init<R: PromptRenderer>(_ renderer: R) {
        self._make = { kind, submit in
            AnyView(renderer.makeView(kind: kind, submit: submit))
        }
    }

    func makeView(kind: PromptKind, submit: @escaping (Any) -> Void) -> AnyView {
        _make(kind, submit)
    }
}

// Clave por "case" de PromptKind, ignorando los valores asociados
public enum PromptCaseKey: Hashable {
    case multipleChoice
    case date
    case textInput

    public init(kind: PromptKind) {
        switch kind {
        case .multipleChoice: self = .multipleChoice
        case .date: self = .date
        case .textInput: self = .textInput
        }
    }
}

// Registry que resuelve por case
public final class PromptRendererRegistry {
    public init() {}

    private var byCase: [PromptCaseKey: AnyPromptRenderer] = [:]

    // API de conveniencia si quieres seguir llamando key(for:)
    public func key(for kind: PromptKind) -> PromptCaseKey { PromptCaseKey(kind: kind) }

    public func register(caseKey: PromptCaseKey, renderer: AnyPromptRenderer) {
        byCase[caseKey] = renderer
    }

    public func resolve(kind: PromptKind) -> AnyPromptRenderer? {
        byCase[PromptCaseKey(kind: kind)]
    }
}
