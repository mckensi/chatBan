import Foundation

// MARK: - FlowContext (type-safe context storage)

/// Almacena respuestas del usuario de forma type-safe durante el flujo del chat.
/// Permite acceso tipado a valores y conversión automática a String para interpolación.
public struct FlowContext {
    private var storage: [String: Any] = [:]

    /// Obtiene o establece un valor con type-safety
    public subscript<T>(key: String, as type: T.Type) -> T? {
        get { storage[key] as? T }
        set { storage[key] = newValue }
    }

    /// Obtiene un valor como Any (para compatibilidad con código existente)
    public subscript(key: String) -> Any? {
        get { storage[key] }
        set { storage[key] = newValue }
    }

    /// Convierte un valor a String para interpolación en mensajes
    public func stringValue(for key: String) -> String? {
        guard let value = storage[key] else { return nil }
        return String(describing: value)
    }

    /// Retorna todas las claves almacenadas
    public var keys: [String] {
        Array(storage.keys)
    }

    /// Retorna el storage completo como diccionario (para compatibilidad)
    public var rawStorage: [String: Any] {
        storage
    }

    public init() {}
}

// MARK: - Step

// Representa un paso neutral del flujo que el motor puede ejecutar.
public struct Step {
    public let id: String
    public let systemMessage: String?
    public let promptKind: PromptKind? // nil si es solo mensaje (sin input)
    public let storeAs: String? // clave para guardar la respuesta en el contexto
    // Transforma la respuesta cruda en pares clave-valor adicionales a guardar en el contexto (opcional)
    public let responseTransformer: ((_ response: Any) -> [String: Any])?
    // Estrategia para decidir el siguiente paso. Recibe el valor de respuesta (si hubo),
    // el contexto acumulado (respuestas previas), y el contexto externo (datos externos)
    // y devuelve el id del siguiente paso o nil si terminó.
    public let nextStepId: (_ response: Any?, _ context: FlowContext, _ externalContext: [String: Any]) -> String?

    public init(
        id: String,
        systemMessage: String?,
        promptKind: PromptKind?,
        storeAs: String?,
        responseTransformer: ((_ response: Any) -> [String: Any])? = nil,
        nextStepId: @escaping (_ response: Any?, _ context: FlowContext, _ externalContext: [String: Any]) -> String?
    ) {
        self.id = id
        self.systemMessage = systemMessage
        self.promptKind = promptKind
        self.storeAs = storeAs
        self.responseTransformer = responseTransformer
        self.nextStepId = nextStepId
    }
}

// Abstracción de origen/mapeador. Cada proveedor expone un conjunto de Steps ya mapeados.
public protocol StepProvider {
    var startStepId: String { get }
    func step(for id: String) -> Step?
}
