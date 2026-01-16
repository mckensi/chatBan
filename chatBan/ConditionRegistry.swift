import Foundation

// MARK: - Condition Handler

/// Un handler que evalúa una condición basada en el contexto
/// - Parameters:
///   - context: Contexto con las respuestas del usuario
///   - externalContext: Contexto externo (backend, config, etc.)
/// - Returns: true si la condición se cumple, false si no
public typealias ConditionHandler = (_ context: FlowContext, _ externalContext: [String: Any]) -> Bool

// MARK: - Condition Registry

/// Registry que almacena y resuelve condiciones personalizadas por nombre.
/// Permite definir lógica de negocio compleja en Swift en lugar de JSON.
public final class ConditionRegistry {
    private var handlers: [String: ConditionHandler] = [:]

    public init() {}

    /// Registra un handler de condición con un nombre único
    /// - Parameters:
    ///   - name: Nombre único de la condición (ej: "isLongTermInvestment")
    ///   - handler: Closure que evalúa la condición
    public func register(_ name: String, handler: @escaping ConditionHandler) {
        handlers[name] = handler
    }

    /// Evalúa una condición por nombre
    /// - Parameters:
    ///   - name: Nombre de la condición a evaluar
    ///   - context: Contexto del flujo (respuestas del usuario)
    ///   - externalContext: Contexto externo (datos del backend, etc.)
    /// - Returns: Resultado de la evaluación, o false si la condición no existe
    public func evaluate(
        _ name: String,
        context: FlowContext,
        externalContext: [String: Any]
    ) -> Bool {
        guard let handler = handlers[name] else {
            print("⚠️ [ConditionRegistry] Condición '\(name)' no encontrada. Retornando false.")
            return false
        }
        return handler(context, externalContext)
    }

    /// Verifica si una condición está registrada
    public func isRegistered(_ name: String) -> Bool {
        handlers[name] != nil
    }

    /// Lista todas las condiciones registradas (útil para debug)
    public var registeredConditions: [String] {
        Array(handlers.keys)
    }
}

// MARK: - Built-in Conditions

extension ConditionRegistry {
    /// Registra condiciones comunes predefinidas
    public func registerBuiltInConditions() {
        // Ejemplo: Verificar si un campo existe
        register("fieldExists") { context, external in
            let fieldName = external["fieldName"] as? String ?? ""
            return context[fieldName] != nil
        }

        // Ejemplo: Verificar si es mayor de edad
        register("isAdult") { context, _ in
            guard let age = context["age", as: Int.self] else { return false }
            return age >= 18
        }

        // Ejemplo: Verificar si el monto es alto
        register("isHighAmount") { context, external in
            guard let amount = context["amount", as: Int.self] else { return false }
            let threshold = external["highAmountThreshold"] as? Int ?? 100000
            return amount >= threshold
        }

        // Ejemplo: Verificar si es inversión a largo plazo (>1 año)
        register("isLongTermInvestment") { context, _ in
            guard let startDate = context["startDate", as: Date.self] else { return false }
            let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
            return startDate > oneYearFromNow
        }

        // Ejemplo: Usuario tiene cuenta activa
        register("hasActiveAccount") { _, external in
            return external["hasActiveAccount"] as? Bool ?? false
        }

        // Ejemplo: Es cliente premium
        register("isPremiumUser") { _, external in
            let tier = external["userTier"] as? String ?? ""
            return tier == "premium" || tier == "vip"
        }
    }
}
