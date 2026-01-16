import Foundation

// MARK: - Flow Validation Errors

public enum FlowValidationError: LocalizedError {
    case duplicateStepId(String)
    case missingStartStep(String)
    case invalidNextStep(stepId: String, invalidNext: String)
    case invalidByChoiceNextStep(stepId: String, choiceId: String, invalidNext: String)
    case potentialInfiniteLoop(cycle: [String])
    case emptyFlow
    case invalidJSON(underlying: Error)

    public var errorDescription: String? {
        switch self {
        case .duplicateStepId(let id):
            return "ID de paso duplicado: '\(id)'"
        case .missingStartStep(let id):
            return "El paso inicial '\(id)' no existe en el flujo"
        case .invalidNextStep(let stepId, let invalidNext):
            return "Paso '\(stepId)' apunta a paso inexistente: '\(invalidNext)'"
        case .invalidByChoiceNextStep(let stepId, let choiceId, let invalidNext):
            return "Paso '\(stepId)' (opción '\(choiceId)') apunta a paso inexistente: '\(invalidNext)'"
        case .potentialInfiniteLoop(let cycle):
            return "Potencial loop infinito detectado: \(cycle.joined(separator: " -> "))"
        case .emptyFlow:
            return "El flujo no puede estar vacío"
        case .invalidJSON(let error):
            return "Error al parsear JSON: \(error.localizedDescription)"
        }
    }
}

// MARK: - DTOs (para el JSON de ejemplo)

private struct FlowDTO: Decodable {
    let start: String
    let steps: [StepDTO]
}

private struct StepDTO: Decodable {
    enum StepType: String, Decodable {
        case textInput
        case multipleChoice
        case date
        case message
    }

    let id: String
    let type: StepType
    let systemMessage: String?
    let storeAs: String?
    let payload: PayloadDTO?
    let next: NextDTO?

    struct PayloadDTO: Decodable {
        // textInput
        let placeholder: String?
        let keyboard: String?
        // multipleChoice
        let allowsMultiple: Bool?
        let layout: String?
        let persistInTimeline: Bool?
        let choices: [ChoiceDTO]?
        // date
        let range: DateRangeDTO?

        struct ChoiceDTO: Decodable {
            let id: String
            let title: String
            let icon: String? // SF Symbol opcional para mostrar en el grid
        }

        struct DateRangeDTO: Decodable {
            let min: String?
            let max: String?
        }
    }

    struct NextDTO: Decodable {
        let `default`: String?
        let byChoiceId: [String: String]?
        let conditional: [ConditionalNext]?
        // Navegación condicional simple por nombre de condición
        let conditionalKey: String?
        let onTrue: String?
        let onFalse: String?
    }
}

// MARK: - ExampleStepProvider

public final class ExampleStepProvider: StepProvider {
    public let startStepId: String
    private let stepsById: [String: Step]
    private let conditionRegistry: ConditionRegistry?

    public init(
        jsonFileName: String = "flow_example",
        bundle: Bundle = .main,
        conditionRegistry: ConditionRegistry? = nil
    ) throws {
        self.conditionRegistry = conditionRegistry
        // Cargar JSON del bundle
        guard let url = bundle.url(forResource: jsonFileName, withExtension: "json") else {
            throw NSError(domain: "ExampleStepProvider", code: 1, userInfo: [NSLocalizedDescriptionKey: "No se encontró \(jsonFileName).json en el bundle"])
        }
        let data = try Data(contentsOf: url)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        let dto: FlowDTO
        do {
            dto = try decoder.decode(FlowDTO.self, from: data)
        } catch {
            throw FlowValidationError.invalidJSON(underlying: error)
        }

        // Validar el flujo antes de mapear
        try Self.validateFlow(dto)

        self.startStepId = dto.start
        self.stepsById = try Self.mapSteps(dto.steps, conditionRegistry: conditionRegistry)
    }

    public func step(for id: String) -> Step? {
        stepsById[id]
    }

    // MARK: - Validation

    private static func validateFlow(_ flow: FlowDTO) throws {
        // 1. Verificar que no esté vacío
        guard !flow.steps.isEmpty else {
            throw FlowValidationError.emptyFlow
        }

        // 2. Verificar IDs únicos
        let ids = flow.steps.map { $0.id }
        let uniqueIds = Set(ids)
        if ids.count != uniqueIds.count {
            // Encontrar el duplicado
            var seen = Set<String>()
            for id in ids {
                if seen.contains(id) {
                    throw FlowValidationError.duplicateStepId(id)
                }
                seen.insert(id)
            }
        }

        // 3. Verificar que el paso inicial existe
        guard uniqueIds.contains(flow.start) else {
            throw FlowValidationError.missingStartStep(flow.start)
        }

        // 4. Verificar que todos los "next.default" apuntan a steps existentes
        for step in flow.steps {
            if let nextId = step.next?.default, !nextId.isEmpty, !uniqueIds.contains(nextId) {
                throw FlowValidationError.invalidNextStep(stepId: step.id, invalidNext: nextId)
            }

            // Verificar next.byChoiceId
            if let byChoice = step.next?.byChoiceId {
                for (choiceId, nextId) in byChoice where !nextId.isEmpty && !uniqueIds.contains(nextId) {
                    throw FlowValidationError.invalidByChoiceNextStep(stepId: step.id, choiceId: choiceId, invalidNext: nextId)
                }
            }

            // Verificar next.conditional
            if let conditionals = step.next?.conditional {
                for conditional in conditionals where !conditional.stepId.isEmpty && !uniqueIds.contains(conditional.stepId) {
                    throw FlowValidationError.invalidNextStep(stepId: step.id, invalidNext: conditional.stepId)
                }
            }
        }

        // 5. Detectar loops infinitos simples (ciclos sin steps tipo "message" con next == nil)
        try detectInfiniteLoops(flow: flow)
    }

    private static func detectInfiniteLoops(flow: FlowDTO) throws {
        let stepsById = Dictionary(uniqueKeysWithValues: flow.steps.map { ($0.id, $0) })

        // Para cada paso, seguir la cadena default y verificar si hay un ciclo sin salida
        for startStep in flow.steps {
            var visited = Set<String>()
            var currentId: String? = startStep.id

            while let id = currentId {
                // Si ya lo visitamos, hay un ciclo
                if visited.contains(id) {
                    // Verificar si es un ciclo sin salida (sin steps tipo message con next == nil)
                    let cycle = Array(visited) + [id]
                    let hasExit = cycle.contains(where: { stepId in
                        guard let step = stepsById[stepId] else { return false }
                        // Un step tiene salida si es tipo message y next es nil, o si next es nil en general
                        return step.next?.default == nil && step.type == .message
                    })
                    if !hasExit {
                        throw FlowValidationError.potentialInfiniteLoop(cycle: cycle)
                    }
                    break
                }

                visited.insert(id)

                // Avanzar al siguiente paso
                guard let step = stepsById[id] else { break }
                currentId = step.next?.default
            }
        }
    }

    // MARK: - Mapping

    private static func mapSteps(_ steps: [StepDTO], conditionRegistry: ConditionRegistry?) throws -> [String: Step] {
        var result: [String: Step] = [:]

        for dto in steps {
            let kind: PromptKind?
            var responseTransformer: ((Any) -> [String: Any])? = nil
            var nextResolver: (Any?, FlowContext, [String: Any]) -> String? = { _, _, _ in dto.next?.default }

            switch dto.type {
            case .textInput:
                let placeholder = dto.payload?.placeholder
                let kb = mapKeyboard(dto.payload?.keyboard ?? "default")
                kind = .textInput(placeholder: placeholder, keyboard: kb)
                nextResolver = Self.buildNextResolver(for: dto, idStringToUUID: [:], conditionRegistry: conditionRegistry)

            case .multipleChoice:
                let allows = dto.payload?.allowsMultiple ?? false
                let layout = mapLayout(dto.payload?.layout ?? "list")
                let persist = dto.payload?.persistInTimeline ?? false
                let choiceDTOs = dto.payload?.choices ?? []

                // Mapping idString -> (uuid, title)
                var idStringToUUID: [String: UUID] = [:]
                var idStringToTitle: [String: String] = [:]
                let choices: [Choice] = choiceDTOs.map { c in
                    let uuid = UUID(uuidString: c.id) ?? UUID()
                    idStringToUUID[c.id] = uuid
                    idStringToTitle[c.id] = c.title
                    return Choice(id: uuid, title: c.title, icon: c.icon)
                }
                kind = .multipleChoice(choices: choices, allowsMultiple: allows, layout: layout, persistInTimeline: persist)

                // Crear nextResolver que evalúa condiciones, byChoiceId, y default en ese orden
                nextResolver = Self.buildNextResolver(
                    for: dto,
                    idStringToUUID: idStringToUUID,
                    conditionRegistry: conditionRegistry
                )

                // Transformer: además de storeAs (UUID), guardar "<storeAs>Title" y "<storeAs>Id"
                if let storeKey = dto.storeAs {
                    responseTransformer = { response in
                        var extras: [String: Any] = [:]
                        if let uuid = response as? UUID,
                           let idString = idStringToUUID.first(where: { $0.value == uuid })?.key,
                           let title = idStringToTitle[idString] {
                            extras["\(storeKey)Title"] = title
                            extras["\(storeKey)Id"] = idString
                        } else if let set = response as? Set<UUID>, let first = set.first,
                                  let idString = idStringToUUID.first(where: { $0.value == first })?.key,
                                  let title = idStringToTitle[idString] {
                            extras["\(storeKey)Title"] = title
                            extras["\(storeKey)Id"] = idString
                        }
                        return extras
                    }
                }

            case .date:
                let range: ClosedRange<Date>? = {
                    guard let r = dto.payload?.range else { return nil }
                    let iso = ISO8601DateFormatter()
                    iso.formatOptions = [.withFullDate]
                    let min = r.min.flatMap { iso.date(from: $0) }
                    let max = r.max.flatMap { iso.date(from: $0) }
                    if let min, let max { return min...max }
                    return nil
                }()
                kind = .date(range: range)
                nextResolver = Self.buildNextResolver(for: dto, idStringToUUID: [:], conditionRegistry: conditionRegistry)

            case .message:
                kind = nil
                nextResolver = Self.buildNextResolver(for: dto, idStringToUUID: [:], conditionRegistry: conditionRegistry)
            }

            let step = Step(
                id: dto.id,
                systemMessage: dto.systemMessage,
                promptKind: kind,
                storeAs: dto.storeAs,
                responseTransformer: responseTransformer,
                nextStepId: nextResolver
            )
            result[dto.id] = step
        }

        return result
    }

    private static func mapKeyboard(_ raw: String) -> TextKeyboardType {
        switch raw.lowercased() {
        case "email": return .email
        case "numberpad", "number": return .numberPad
        default: return .default
        }
    }

    private static func mapLayout(_ raw: String) -> MultipleChoiceLayout {
        switch raw.lowercased() {
        case "grid": return .grid(columns: 2)
        default: return .list
        }
    }

    private static func buildNextResolver(
        for dto: StepDTO,
        idStringToUUID: [String: UUID],
        conditionRegistry: ConditionRegistry?
    ) -> (Any?, FlowContext, [String: Any]) -> String? {
        return { response, context, externalContext in
            // 1. Evaluar condición por nombre (conditionalKey) - prioridad más alta
            if let conditionalKey = dto.next?.conditionalKey,
               let onTrue = dto.next?.onTrue,
               let onFalse = dto.next?.onFalse,
               let registry = conditionRegistry {
                let result = registry.evaluate(conditionalKey, context: context, externalContext: externalContext)
                return result ? onTrue : onFalse
            }

            // 2. Evaluar condiciones declarativas (conditional array)
            if let conditionals = dto.next?.conditional {
                for conditional in conditionals {
                    // Evaluar condición simple
                    if let condition = conditional.condition {
                        if ConditionEvaluator.evaluate(
                            condition: condition,
                            context: context,
                            externalContext: externalContext
                        ) {
                            return conditional.stepId
                        }
                    }

                    // Evaluar condiciones compuestas (AND/OR)
                    if let conditions = conditional.conditions {
                        if ConditionEvaluator.evaluate(
                            conditions: conditions,
                            context: context,
                            externalContext: externalContext
                        ) {
                            return conditional.stepId
                        }
                    }
                }
            }

            // 3. Evaluar byChoiceId (para compatibilidad con lógica existente)
            if let byChoice = dto.next?.byChoiceId {
                if let selected = response as? UUID,
                   let idString = idStringToUUID.first(where: { $0.value == selected })?.key,
                   let nextId = byChoice[idString] {
                    return nextId
                } else if let set = response as? Set<UUID>, let first = set.first,
                          let idString = idStringToUUID.first(where: { $0.value == first })?.key,
                          let nextId = byChoice[idString] {
                    return nextId
                }
            }

            // 4. Fallback al default
            return dto.next?.default
        }
    }
}
