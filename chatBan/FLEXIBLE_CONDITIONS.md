# Sistema de Condiciones Flexibles

Este documento explica el nuevo sistema de condiciones personalizadas donde **la lógica vive en Swift, no en JSON**.

## 🎯 Problema que Resuelve

### ❌ Sistema Anterior (Rígido)
```json
{
  "condition": {
    "field": "startDate",
    "operator": "greaterThan",
    "value": "2025-01-01"
  }
}
```
**Problema**: No puedes hacer cálculos como "fecha > 1 año desde hoy"

### ✅ Sistema Nuevo (Flexible)
```json
{
  "conditionalKey": "isLongTermInvestment",
  "onTrue": "advancedOptions",
  "onFalse": "basicOptions"
}
```

```swift
// ContentView.swift - La lógica vive aquí
conditionRegistry.register("isLongTermInvestment") { context, _ in
    guard let startDate = context["startDate", as: Date.self] else { return false }
    let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date())!
    return startDate > oneYearFromNow
}
```

## 📖 Cómo Funciona

### 1. Define la Condición en Swift

```swift
// En ContentView.swift o donde inicializas el engine
let conditionRegistry = ConditionRegistry()

// Registrar condición personalizada
conditionRegistry.register("isLongTermInvestment") { context, externalContext in
    guard let startDate = context["startDate", as: Date.self] else { return false }
    let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
    return startDate > oneYearFromNow
}
```

### 2. Referencia la Condición en el JSON

```json
{
  "id": "askStartDate",
  "type": "date",
  "storeAs": "startDate",
  "next": {
    "conditionalKey": "isLongTermInvestment",
    "onTrue": "longTermFlow",
    "onFalse": "shortTermFlow"
  }
}
```

### 3. El Engine Evalúa Automáticamente

Cuando el usuario responde:
1. Se guarda `startDate` en el context
2. Se evalúa `isLongTermInvestment` usando el registry
3. Salta a `longTermFlow` o `shortTermFlow` según el resultado

## 🔧 API del ConditionRegistry

### Registrar Condición

```swift
conditionRegistry.register("nombreCondicion") { context, externalContext in
    // Tu lógica aquí
    return true // o false
}
```

**Parámetros del Closure:**
- `context: FlowContext` - Respuestas del usuario
- `externalContext: [String: Any]` - Datos del backend

**Retorna:** `Bool` - `true` ejecuta `onTrue`, `false` ejecuta `onFalse`

### Acceder al Context

```swift
// Acceso type-safe
let age = context["age", as: Int.self]
let name = context["name", as: String.self]
let date = context["startDate", as: Date.self]

// Para multipleChoice, usa los campos generados automáticamente
let goalTitle = context["investTargetTitle", as: String.self]  // "Casa", "Carro", etc.
let goalId = context["investTargetId", as: String.self]        // UUID string
```

### Acceder al External Context

```swift
conditionRegistry.register("isPremiumUser") { context, external in
    let tier = external["userTier"] as? String
    return tier == "premium" || tier == "vip"
}
```

## 📝 Ejemplos Completos

### Ejemplo 1: Validar Fecha

```swift
// Inversión a largo plazo (>1 año)
conditionRegistry.register("isLongTermInvestment") { context, _ in
    guard let startDate = context["startDate", as: Date.self] else { return false }
    let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date())!
    return startDate > oneYearFromNow
}
```

```json
{
  "id": "askStartDate",
  "type": "date",
  "storeAs": "startDate",
  "next": {
    "conditionalKey": "isLongTermInvestment",
    "onTrue": "longTermOptions",
    "onFalse": "shortTermOptions"
  }
}
```

### Ejemplo 2: Validar Monto

```swift
// Inversión de alto valor
conditionRegistry.register("isHighValueInvestment") { context, _ in
    guard let amountString = context["amount", as: String.self],
          let amount = Double(amountString) else { return false }
    return amount > 100000
}
```

```json
{
  "id": "askAmount",
  "type": "textInput",
  "storeAs": "amount",
  "next": {
    "conditionalKey": "isHighValueInvestment",
    "onTrue": "premiumFlow",
    "onFalse": "standardFlow"
  }
}
```

### Ejemplo 3: Múltiples Campos

```swift
// Perfil agresivo: joven + alto monto + largo plazo
conditionRegistry.register("isAggressiveProfile") { context, _ in
    guard let age = context["age", as: Int.self],
          let amountStr = context["amount", as: String.self],
          let amount = Double(amountStr),
          let startDate = context["startDate", as: Date.self] else {
        return false
    }

    let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date())!
    let isYoung = age < 35
    let isHighAmount = amount > 50000
    let isLongTerm = startDate > oneYearFromNow

    return isYoung && isHighAmount && isLongTerm
}
```

### Ejemplo 4: Con External Context

```swift
// Solo para clientes existentes con buen historial
conditionRegistry.register("canAccessPremium") { context, external in
    let hasAccount = external["hasActiveAccount"] as? Bool ?? false
    let creditScore = external["creditScore"] as? Int ?? 0

    guard let amountStr = context["amount", as: String.self],
          let amount = Double(amountStr) else {
        return false
    }

    return hasAccount && creditScore > 700 && amount > 50000
}
```

### Ejemplo 5: Validación Compleja

```swift
// Elegibilidad basada en múltiples factores
conditionRegistry.register("isEligibleForSpecialOffer") { context, external in
    // Validar país
    let country = external["countryCode"] as? String ?? ""
    let validCountries = ["CO", "MX", "AR"]
    guard validCountries.contains(country) else { return false }

    // Validar edad
    guard let age = context["age", as: Int.self],
          age >= 25 && age <= 65 else { return false }

    // Validar objetivo
    let goal = context["investTargetTitle", as: String.self]
    let eligibleGoals = ["Casa", "Retiro"]
    guard let goal, eligibleGoals.contains(goal) else { return false }

    // Validar monto
    guard let amountStr = context["amount", as: String.self],
          let amount = Double(amountStr),
          amount >= 20000 && amount <= 500000 else { return false }

    return true
}
```

### Ejemplo 6: Lógica con Fecha Relativa

```swift
// Inversión dentro de los próximos 6 meses
conditionRegistry.register("isNearTermGoal") { context, _ in
    guard let startDate = context["startDate", as: Date.self] else { return false }

    let now = Date()
    let sixMonthsFromNow = Calendar.current.date(byAdding: .month, value: 6, to: now)!

    return startDate <= sixMonthsFromNow
}
```

## 🔄 Orden de Evaluación

El sistema evalúa condiciones en este orden:

1. **`conditionalKey`** (Registry) - Mayor prioridad
2. **`conditional`** (Declarativo - array de condiciones)
3. **`byChoiceId`** (Navegación por choice)
4. **`default`** - Fallback

```json
{
  "next": {
    "conditionalKey": "myCondition",
    "onTrue": "A",
    "onFalse": "B",
    "conditional": [...],
    "byChoiceId": {...},
    "default": "C"
  }
}
```

## 🎨 Condiciones Pre-Construidas

El `ConditionRegistry` incluye condiciones comunes:

```swift
conditionRegistry.registerBuiltInConditions()
```

**Condiciones disponibles:**
- `isAdult` - Edad >= 18
- `hasActiveAccount` - external.hasActiveAccount == true
- `isPremiumUser` - external.userTier == "premium" o "vip"
- `isHighAmount` - amount >= 100000 (configurable)
- `isLongTermInvestment` - startDate > 1 año desde hoy
- `fieldExists` - Verifica si un campo existe

**Uso:**
```json
{
  "next": {
    "conditionalKey": "isAdult",
    "onTrue": "adultFlow",
    "onFalse": "minorMessage"
  }
}
```

## 🚀 Setup Completo

```swift
// ContentView.swift
import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel: ChatViewModel

    init() {
        let registry = PromptRendererRegistry()
        registry.register(caseKey: .multipleChoice, renderer: MultipleChoiceRenderer())
        registry.register(caseKey: .date, renderer: DatePickerRenderer())
        registry.register(caseKey: .textInput, renderer: TextInputRenderer())

        // 1. Crear ConditionRegistry
        let conditionRegistry = ConditionRegistry()
        conditionRegistry.registerBuiltInConditions()

        // 2. Registrar condiciones personalizadas
        conditionRegistry.register("isLongTermInvestment") { context, _ in
            guard let startDate = context["startDate", as: Date.self] else { return false }
            let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date())!
            return startDate > oneYearFromNow
        }

        conditionRegistry.register("isHighValueInvestment") { context, _ in
            guard let amountString = context["amount", as: String.self],
                  let amount = Double(amountString) else { return false }
            return amount > 100000
        }

        // 3. Crear provider con registry
        let provider = try! ExampleStepProvider(
            jsonFileName: "flow_example",
            bundle: .main,
            conditionRegistry: conditionRegistry
        )

        // 4. Crear engine con registry
        let externalContext: [String: Any] = [
            "hasActiveAccount": true,
            "countryCode": "CO",
            "userTier": "premium"
        ]

        let engine = StepEngine(
            provider: provider,
            externalContext: externalContext,
            conditionRegistry: conditionRegistry
        )

        _viewModel = StateObject(wrappedValue: ChatViewModel(engine: engine, registry: registry))
    }

    var body: some View {
        ChatView(viewModel: viewModel)
    }
}
```

## 💡 Casos de Uso Reales

### Caso 1: Mostrar Steps Opcionales según Fecha

```swift
// Si la fecha es > 1 año, mostrar opciones avanzadas
conditionRegistry.register("shouldShowAdvancedOptions") { context, _ in
    guard let startDate = context["startDate", as: Date.self] else { return false }
    let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date())!
    return startDate > oneYearFromNow
}
```

```json
{
  "id": "checkDate",
  "type": "message",
  "systemMessage": "Analizando tu horizonte de inversión...",
  "next": {
    "conditionalKey": "shouldShowAdvancedOptions",
    "onTrue": "advancedOptionsStep",
    "onFalse": "skipToSummary"
  }
}
```

### Caso 2: Flujo Diferente por País

```swift
conditionRegistry.register("isLatinAmerica") { _, external in
    let country = external["countryCode"] as? String ?? ""
    return ["CO", "MX", "AR", "CL", "PE"].contains(country)
}
```

```json
{
  "next": {
    "conditionalKey": "isLatinAmerica",
    "onTrue": "latinAmericaFlow",
    "onFalse": "internationalFlow"
  }
}
```

### Caso 3: Feature Flags

```swift
conditionRegistry.register("hasNewUIEnabled") { _, external in
    let flags = external["featureFlags"] as? [String: Bool] ?? [:]
    return flags["newUI"] == true
}
```

```json
{
  "next": {
    "conditionalKey": "hasNewUIEnabled",
    "onTrue": "newUIFlow",
    "onFalse": "legacyUIFlow"
  }
}
```

## 🔍 Debugging

### Ver Condiciones Registradas

```swift
print("Condiciones registradas:", conditionRegistry.registeredConditions)
// Output: ["isLongTermInvestment", "isHighValueInvestment", "isAdult", ...]
```

### Verificar si una Condición Existe

```swift
if conditionRegistry.isRegistered("myCondition") {
    print("Condición encontrada")
} else {
    print("⚠️ Condición 'myCondition' no existe")
}
```

### Logs Automáticos

Si una condición no está registrada, el registry imprime:
```
⚠️ [ConditionRegistry] Condición 'invalidCondition' no encontrada. Retornando false.
```

## ✅ Ventajas del Sistema

1. **Lógica Compleja** - Cálculos, fechas relativas, validaciones multi-campo
2. **Type-Safe** - Acceso tipado al context
3. **Reutilizable** - Una condición sirve para múltiples steps
4. **Testeable** - Puedes hacer unit tests de las condiciones
5. **Sin Modificar JSON** - La lógica de negocio cambia sin tocar el JSON
6. **Backend-Driven** - External context permite control desde el backend

## ⚠️ Consideraciones

1. **Nombrar bien las condiciones** - Usa nombres descriptivos como `isLongTermInvestment`, no `check1`
2. **Siempre retornar Bool** - El handler debe retornar `true` o `false`
3. **Manejar casos nil** - Usa `guard let` para campos opcionales
4. **onTrue y onFalse son obligatorios** - Ambos deben apuntar a steps válidos
5. **Registrar antes de crear el provider** - El registry debe existir al parsear el JSON

## 📚 Comparación

| Aspecto | Sistema Declarativo | Sistema Registry |
|---------|---------------------|------------------|
| **Definición** | En JSON | En Swift |
| **Flexibilidad** | Limitada | Ilimitada |
| **Cálculos** | ❌ No | ✅ Sí |
| **Fechas Relativas** | ❌ No | ✅ Sí |
| **Multi-Campo** | ⚠️ Con AND/OR | ✅ Fácil |
| **Backend Logic** | ❌ No | ✅ Sí |
| **Testeable** | ⚠️ Difícil | ✅ Fácil |
| **Reutilizable** | ❌ No | ✅ Sí |

## 🎯 Recomendación

**Usa conditionalKey cuando:**
- Necesitas cálculos (fechas, matemáticas)
- La lógica puede cambiar frecuentemente
- Necesitas datos del backend
- La condición es compleja o multi-campo

**Usa conditional (declarativo) cuando:**
- La lógica es simple (equals, greaterThan)
- No necesitas cálculos
- Quieres que no-developers puedan modificar el JSON
