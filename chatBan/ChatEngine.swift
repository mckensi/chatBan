import Foundation

public protocol ChatEngine {
    // Devuelve el siguiente prompt a mostrar (o nil si no hay más) y opcionalmente un mensaje del sistema
    func start() -> (systemMessage: String?, prompt: PromptKind?)
    func handleResponse(_ value: Any) -> (systemMessage: String?, prompt: PromptKind?)

    // Retorna mensajes intermedios acumulados (para steps tipo "message")
    // Debe drenar (vaciar) el buffer después de retornar los mensajes
    func drainIntermediateMessages() -> [String]
}

// Un motor de ejemplo con un flujo simple de "inversión"
@MainActor
public final class ExampleInvestmentFlowEngine: ChatEngine {
    private enum Step {
        case askName
        case askGoal
        case askRisk
        case askStartDate
        case finished
    }

    private var step: Step = .askName

    // Estado acumulado
    private var name: String?
    private var goalChoice: Choice?
    private var riskChoice: Choice?
    private var startDate: Date?

    // Choices que necesitamos mapear por ID en pasos posteriores
    private var goalChoices: [Choice] = []
    private var riskChoices: [Choice] = []

    public init() {}

    public func start() -> (systemMessage: String?, prompt: PromptKind?) {
        step = .askName
        let msg = "Hola 👋 Soy tu asistente de inversiones. ¿Cómo te llamas?"
        let prompt: PromptKind = .textInput(placeholder: "Tu nombre", keyboard: .default)
        return (msg, prompt)
    }

    public func handleResponse(_ value: Any) -> (systemMessage: String?, prompt: PromptKind?) {
        switch step {
        case .askName:
            // Guardar nombre y saludar de forma personalizada
            name = (value as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            step = .askGoal

            // Siguiente: preguntar objetivo (con opción "Carro" para tu ejemplo)
            goalChoices = [
                Choice(title: "Casa", icon: "house"),
                Choice(title: "Carro", icon: "car.fill"),
                Choice(title: "Ahorro", icon: "banknote")
            ]
            let msg = "Hola, \(name ?? "inversionista"). Vamos a revisar tus metas. ¿Cuál es tu objetivo principal?"
            let prompt: PromptKind = .multipleChoice(
                choices: goalChoices,
                allowsMultiple: false,
                layout: .grid(columns: 3),
                persistInTimeline: true
            )
            return (msg, prompt)

        case .askGoal:
            // Resolver el título de la opción seleccionada
            if let id = value as? UUID {
                goalChoice = goalChoices.first(where: { $0.id == id })
            } else if let set = value as? Set<UUID>, let first = set.first {
                goalChoice = goalChoices.first(where: { $0.id == first })
            }

            step = .askRisk

            // Mensaje personalizado según objetivo (ej. "Carro")
            let goalText = goalChoice?.title ?? "tu objetivo"
            let personalized = "Genial, \(goalText.lowercased()) te llevará más lejos."

            // Preparar pregunta de riesgo
            riskChoices = [
                Choice(title: "Bajo"),
                Choice(title: "Medio"),
                Choice(title: "Alto")
            ]
            let nextPrompt: PromptKind = .multipleChoice(
                choices: riskChoices,
                allowsMultiple: false,
                layout: .list,
                persistInTimeline: true
            )
            // Concatenamos el mensaje personalizado con la siguiente pregunta
            let msg = "\(personalized) ¿Qué nivel de riesgo prefieres?"
            return (msg, nextPrompt)

        case .askRisk:
            if let id = value as? UUID {
                riskChoice = riskChoices.first(where: { $0.id == id })
            } else if let set = value as? Set<UUID>, let first = set.first {
                riskChoice = riskChoices.first(where: { $0.id == first })
            }

            step = .askStartDate
            let msg = "Perfecto. ¿Desde qué fecha quieres iniciar?"
            let next: PromptKind = .date(range: nil)
            return (msg, next)

        case .askStartDate:
            startDate = value as? Date
            step = .finished

            let formatter = DateFormatter()
            formatter.dateStyle = .medium
            let dateText = startDate.map { formatter.string(from: $0) } ?? "una fecha"

            let nameText = name ?? "inversionista"
            let goalText = goalChoice?.title ?? "objetivo no definido"
            let riskText = riskChoice?.title ?? "sin especificar"

            let msg = "Gracias \(nameText). Meta: \(goalText). Riesgo: \(riskText). Inicio: \(dateText). ¡Flujo completado!"
            return (msg, nil)

        case .finished:
            return ("Flujo ya completado.", nil)
        }
    }

    public func drainIntermediateMessages() -> [String] {
        // ExampleInvestmentFlowEngine no usa mensajes intermedios
        return []
    }
}
