import Foundation

// MARK: - Condition Models

public enum ConditionOperator: String, Decodable {
    case equals
    case notEquals
    case greaterThan
    case greaterThanOrEqual
    case lessThan
    case lessThanOrEqual
    case contains
    case notContains
    case `in`
    case notIn
    case exists
    case notExists
}

public enum LogicalOperator: String, Decodable {
    case and
    case or
}

public struct Condition: Decodable {
    let field: String
    let `operator`: ConditionOperator
    let value: AnyCodable?

    enum CodingKeys: String, CodingKey {
        case field
        case `operator`
        case value
    }
}

public struct CompositeCondition: Decodable {
    let `operator`: LogicalOperator
    let rules: [Condition]

    enum CodingKeys: String, CodingKey {
        case `operator`
        case rules
    }
}

public struct ConditionalNext: Decodable {
    let condition: Condition?
    let conditions: CompositeCondition?
    let stepId: String
}

// MARK: - AnyCodable Helper

public struct AnyCodable: Codable {
    public let value: Any

    public init(_ value: Any) {
        self.value = value
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if let bool = try? container.decode(Bool.self) {
            value = bool
        } else if let int = try? container.decode(Int.self) {
            value = int
        } else if let double = try? container.decode(Double.self) {
            value = double
        } else if let string = try? container.decode(String.self) {
            value = string
        } else if let array = try? container.decode([AnyCodable].self) {
            value = array.map { $0.value }
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported type"
            )
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()

        switch value {
        case let bool as Bool:
            try container.encode(bool)
        case let int as Int:
            try container.encode(int)
        case let double as Double:
            try container.encode(double)
        case let string as String:
            try container.encode(string)
        case let array as [Any]:
            try container.encode(array.map { AnyCodable($0) })
        default:
            throw EncodingError.invalidValue(
                value,
                EncodingError.Context(codingPath: [], debugDescription: "Unsupported type")
            )
        }
    }
}

// MARK: - Condition Evaluator

public final class ConditionEvaluator {

    /// Evalúa una condición simple contra el contexto
    public static func evaluate(
        condition: Condition,
        context: FlowContext,
        externalContext: [String: Any] = [:]
    ) -> Bool {
        let fieldValue = resolveFieldValue(field: condition.field, context: context, externalContext: externalContext)
        let expectedValue = condition.value?.value

        switch condition.operator {
        case .equals:
            return isEqual(fieldValue, expectedValue)

        case .notEquals:
            return !isEqual(fieldValue, expectedValue)

        case .greaterThan:
            return compare(fieldValue, expectedValue, using: >) ||
                   compareDouble(fieldValue, expectedValue, using: >) ||
                   compareString(fieldValue, expectedValue, using: >)

        case .greaterThanOrEqual:
            return compare(fieldValue, expectedValue, using: >=) ||
                   compareDouble(fieldValue, expectedValue, using: >=) ||
                   compareString(fieldValue, expectedValue, using: >=)

        case .lessThan:
            return compare(fieldValue, expectedValue, using: <) ||
                   compareDouble(fieldValue, expectedValue, using: <) ||
                   compareString(fieldValue, expectedValue, using: <)

        case .lessThanOrEqual:
            return compare(fieldValue, expectedValue, using: <=) ||
                   compareDouble(fieldValue, expectedValue, using: <=) ||
                   compareString(fieldValue, expectedValue, using: <=)

        case .contains:
            return containsValue(fieldValue, expectedValue)

        case .notContains:
            return !containsValue(fieldValue, expectedValue)

        case .in:
            return isInArray(fieldValue, expectedValue)

        case .notIn:
            return !isInArray(fieldValue, expectedValue)

        case .exists:
            return fieldValue != nil

        case .notExists:
            return fieldValue == nil
        }
    }

    /// Evalúa condiciones compuestas (AND/OR)
    public static func evaluate(
        conditions: CompositeCondition,
        context: FlowContext,
        externalContext: [String: Any] = [:]
    ) -> Bool {
        let results = conditions.rules.map {
            evaluate(condition: $0, context: context, externalContext: externalContext)
        }

        switch conditions.operator {
        case .and:
            return results.allSatisfy { $0 }
        case .or:
            return results.contains { $0 }
        }
    }

    // MARK: - Private Helpers

    private static func resolveFieldValue(
        field: String,
        context: FlowContext,
        externalContext: [String: Any]
    ) -> Any? {
        // Soporte para campos externos: "external.fieldName"
        if field.hasPrefix("external.") {
            let key = String(field.dropFirst("external.".count))
            return externalContext[key]
        }

        // Campo del contexto normal
        return context[field]
    }

    private static func isEqual(_ lhs: Any?, _ rhs: Any?) -> Bool {
        guard let lhs = lhs, let rhs = rhs else { return lhs == nil && rhs == nil }

        if let lhsString = lhs as? String, let rhsString = rhs as? String {
            return lhsString == rhsString
        }
        if let lhsInt = asInt(lhs), let rhsInt = asInt(rhs) {
            return lhsInt == rhsInt
        }
        if let lhsDouble = asDouble(lhs), let rhsDouble = asDouble(rhs) {
            return lhsDouble == rhsDouble
        }
        if let lhsBool = lhs as? Bool, let rhsBool = rhs as? Bool {
            return lhsBool == rhsBool
        }

        return false
    }

    private static func compare(_ lhs: Any?, _ rhs: Any?, using comparator: (Int, Int) -> Bool) -> Bool {
        if let lhsInt = asInt(lhs), let rhsInt = asInt(rhs) {
            return comparator(lhsInt, rhsInt)
        }
        return false
    }

    private static func compareDouble(_ lhs: Any?, _ rhs: Any?, using comparator: (Double, Double) -> Bool) -> Bool {
        if let lhsDouble = asDouble(lhs), let rhsDouble = asDouble(rhs) {
            return comparator(lhsDouble, rhsDouble)
        }
        return false
    }

    private static func compareString(_ lhs: Any?, _ rhs: Any?, using comparator: (String, String) -> Bool) -> Bool {
        if let lhsString = lhs as? String, let rhsString = rhs as? String {
            return comparator(lhsString, rhsString)
        }
        return false
    }

    private static func containsValue(_ container: Any?, _ value: Any?) -> Bool {
        guard let value = value else { return false }

        if let string = container as? String, let searchString = value as? String {
            return string.contains(searchString)
        }
        if let array = container as? [Any] {
            return array.contains { isEqual($0, value) }
        }

        return false
    }

    private static func isInArray(_ value: Any?, _ array: Any?) -> Bool {
        guard let value = value, let array = array as? [Any] else { return false }
        return array.contains { isEqual(value, $0) }
    }

    private static func asInt(_ value: Any?) -> Int? {
        if let int = value as? Int {
            return int
        }
        if let double = value as? Double {
            return Int(double)
        }
        if let string = value as? String, let int = Int(string) {
            return int
        }
        return nil
    }

    private static func asDouble(_ value: Any?) -> Double? {
        if let double = value as? Double {
            return double
        }
        if let int = value as? Int {
            return Double(int)
        }
        if let string = value as? String, let double = Double(string) {
            return double
        }
        return nil
    }
}
