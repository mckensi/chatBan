import Foundation

// MARK: - Step Engine Errors

public enum StepEngineError: LocalizedError {
    case stepNotFound(String)
    case flowNotInitialized

    public var errorDescription: String? {
        switch self {
        case .stepNotFound(let stepId):
            return "Paso '\(stepId)' no encontrado en el flujo"
        case .flowNotInitialized:
            return "El flujo no ha sido inicializado"
        }
    }
}

// MARK: - Step Engine

// Motor genérico que implementa ChatEngine orquestando Steps provistos por un StepProvider.
@MainActor
public final class StepEngine: ChatEngine {
    private let provider: StepProvider
    private var currentStepId: String?
    // Contexto de respuestas acumuladas por clave storeAs (type-safe)
    private var context: FlowContext = FlowContext()
    // Contexto externo (datos del backend, configuración, flags, etc.)
    public var externalContext: [String: Any] = [:]
    // Registry de condiciones personalizadas
    public let conditionRegistry: ConditionRegistry

    // Buffer de mensajes "message" intermedios para que el VM los añada al timeline
    private var intermediateMessages: [String] = []

    public init(
        provider: StepProvider,
        externalContext: [String: Any] = [:],
        conditionRegistry: ConditionRegistry = ConditionRegistry()
    ) {
        self.provider = provider
        self.externalContext = externalContext
        self.conditionRegistry = conditionRegistry
    }

    // Permite al VM drenar los mensajes intermedios y mostrarlos en el timeline
    public func drainIntermediateMessages() -> [String] {
        let out = intermediateMessages
        intermediateMessages.removeAll()
        return out
    }

    public func start() -> (systemMessage: String?, prompt: PromptKind?) {
        currentStepId = provider.startStepId
        return advanceThroughMessageOnlySteps()
    }

    public func handleResponse(_ value: Any) -> (systemMessage: String?, prompt: PromptKind?) {
        guard let stepId = currentStepId else {
            let error = StepEngineError.flowNotInitialized
            print("❌ [StepEngine] Error: \(error.localizedDescription)")
            return (error.localizedDescription, nil)
        }

        guard let step = provider.step(for: stepId) else {
            let error = StepEngineError.stepNotFound(stepId)
            print("❌ [StepEngine] Error: \(error.localizedDescription)")
            return (error.localizedDescription, nil)
        }

        if let key = step.storeAs {
            context[key] = value
        }
        if let transform = step.responseTransformer {
            let extras = transform(value)
            for (k, v) in extras { context[k] = v }
        }

        let nextId = step.nextStepId(value, context, externalContext)
        currentStepId = nextId

        return advanceThroughMessageOnlySteps()
    }

    // Avanza automáticamente por pasos que no requieren input (promptKind == nil)
    // Acumula sus mensajes (interpolados) en intermediateMessages.
    private func advanceThroughMessageOnlySteps() -> (systemMessage: String?, prompt: PromptKind?) {
        while let stepId = currentStepId, let step = provider.step(for: stepId) {
            if let kind = step.promptKind {
                let msg = interpolate(step.systemMessage, with: context)
                return (msg, kind)
            } else {
                // Step tipo message: interpolar y acumular, luego avanzar
                if let msg = interpolate(step.systemMessage, with: context) {
                    intermediateMessages.append(msg)
                }
                let nextId = step.nextStepId(nil, context, externalContext)
                currentStepId = nextId
                if nextId == nil {
                    // Era un mensaje final
                    return (nil, nil)
                }
                continue
            }
        }
        return (nil, nil)
    }

    // Reemplaza {clave} por el valor String convertible del contexto
    private func interpolate(_ template: String?, with ctx: FlowContext) -> String? {
        guard var text = template else { return nil }
        let ns = text as NSString
        let pattern = #"\{([a-zA-Z0-9_]+)\}"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let matches = regex.matches(in: text, options: [], range: NSRange(location: 0, length: ns.length))
        for match in matches.reversed() {
            let keyRange = match.range(at: 1)
            if let r = Range(keyRange, in: text) {
                let key = String(text[r])
                let value = ctx.stringValue(for: key) ?? ""
                let fullRange = match.range(at: 0)
                if let fr = Range(fullRange, in: text) {
                    text.replaceSubrange(fr, with: value)
                }
            }
        }
        return text
    }
}
