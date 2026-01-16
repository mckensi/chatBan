# Sistema de Navegación Condicional

Este documento explica cómo usar el sistema de navegación condicional para crear flujos dinámicos basados en respuestas del usuario y factores externos.

## Conceptos Clave

### 1. **Contexto Interno** (`FlowContext`)
- Almacena las respuestas del usuario durante el flujo
- Se llena automáticamente con `storeAs`
- Acceso: `{ "field": "age", "operator": "greaterThan", "value": 18 }`

### 2. **Contexto Externo** (`externalContext`)
- Datos del backend, configuración, feature flags, etc.
- Se configura al inicializar el `StepEngine`
- Acceso: `{ "field": "external.hasActiveAccount", "operator": "equals", "value": true }`

## Operadores Disponibles

| Operador | Descripción | Tipos Soportados | Ejemplo |
|----------|-------------|------------------|---------|
| `equals` | Igualdad exacta | string, int, bool | `"Bajo"`, `18`, `true` |
| `notEquals` | Desigualdad | string, int, bool | `"Alto"` |
| `greaterThan` | Mayor que | int, double, string | `30`, `1000.50` |
| `greaterThanOrEqual` | Mayor o igual | int, double, string | `18` |
| `lessThan` | Menor que | int, double, string | `65` |
| `lessThanOrEqual` | Menor o igual | int, double, string | `100` |
| `contains` | Contiene substring/elemento | string, array | `"Premium"` |
| `notContains` | No contiene | string, array | `"Basic"` |
| `in` | Valor está en array | any | `["CO", "MX", "AR"]` |
| `notIn` | Valor no está en array | any | `["US", "CA"]` |
| `exists` | Campo existe | any | (no requiere value) |
| `notExists` | Campo no existe | any | (no requiere value) |

## Tipos de Condiciones

### 1. Condición Simple

```json
{
  "next": {
    "conditional": [
      {
        "condition": {
          "field": "age",
          "operator": "greaterThanOrEqual",
          "value": 18
        },
        "stepId": "adultFlow"
      }
    ],
    "default": "minorFlow"
  }
}
```

### 2. Condiciones Compuestas (AND)

```json
{
  "next": {
    "conditional": [
      {
        "conditions": {
          "operator": "and",
          "rules": [
            { "field": "age", "operator": "greaterThan", "value": 30 },
            { "field": "amount", "operator": "greaterThan", "value": 100000 },
            { "field": "investmentGoalTitle", "operator": "equals", "value": "Retiro" }
          ]
        },
        "stepId": "premiumRetirementFlow"
      }
    ],
    "default": "standardFlow"
  }
}
```

### 3. Condiciones Compuestas (OR)

```json
{
  "next": {
    "conditional": [
      {
        "conditions": {
          "operator": "or",
          "rules": [
            { "field": "amount", "operator": "lessThan", "value": 10000 },
            { "field": "age", "operator": "lessThan", "value": 25 }
          ]
        },
        "stepId": "basicFlow"
      }
    ],
    "default": "standardFlow"
  }
}
```

### 4. Contexto Externo

```json
{
  "next": {
    "conditional": [
      {
        "condition": {
          "field": "external.hasActiveAccount",
          "operator": "equals",
          "value": true
        },
        "stepId": "existingCustomer"
      },
      {
        "condition": {
          "field": "external.countryCode",
          "operator": "in",
          "value": ["CO", "MX", "AR"]
        },
        "stepId": "latinAmericaFlow"
      }
    ],
    "default": "newCustomer"
  }
}
```

## Orden de Evaluación

El sistema evalúa las condiciones en este orden:

1. **`conditional`** - Condiciones dinámicas (mayor prioridad)
2. **`byChoiceId`** - Navegación basada en choice seleccionado
3. **`default`** - Fallback si ninguna condición se cumple

```json
{
  "next": {
    "conditional": [
      { "condition": {...}, "stepId": "A" }
    ],
    "byChoiceId": {
      "choice-uuid": "B"
    },
    "default": "C"
  }
}
```

**Resultado**: Si la condición se cumple → A, sino si se seleccionó choice → B, sino → C

## Campos Disponibles

### Campos del Usuario (Context Interno)

Cualquier campo que tenga `storeAs` está disponible:

```json
{
  "id": "askName",
  "storeAs": "name"
}
// Disponible como: { "field": "name", ... }
```

### Campos Generados Automáticamente

Para `multipleChoice`, se generan automáticamente:

```json
{
  "storeAs": "investTarget"
}
// Genera:
// - investTarget (UUID)
// - investTargetTitle (string: "Casa")
// - investTargetId (string: "00000000-...")
```

Ejemplo de uso:
```json
{
  "condition": {
    "field": "investTargetTitle",
    "operator": "equals",
    "value": "Casa"
  }
}
```

## Ejemplos Completos

### Ejemplo 1: Flujo por Edad

```json
{
  "id": "askAge",
  "type": "textInput",
  "systemMessage": "¿Cuál es tu edad?",
  "storeAs": "age",
  "payload": { "keyboard": "numberPad" },
  "next": {
    "conditional": [
      {
        "condition": {
          "field": "age",
          "operator": "lessThan",
          "value": 18
        },
        "stepId": "minorMessage"
      },
      {
        "condition": {
          "field": "age",
          "operator": "greaterThan",
          "value": 65
        },
        "stepId": "seniorFlow"
      }
    ],
    "default": "adultFlow"
  }
}
```

### Ejemplo 2: Múltiples Condiciones

```json
{
  "id": "determineInvestmentType",
  "type": "message",
  "systemMessage": "Analizando tu perfil...",
  "next": {
    "conditional": [
      {
        "conditions": {
          "operator": "and",
          "rules": [
            { "field": "age", "operator": "lessThan", "value": 35 },
            { "field": "riskToleranceTitle", "operator": "equals", "value": "Alto" }
          ]
        },
        "stepId": "aggressiveInvestment"
      },
      {
        "conditions": {
          "operator": "or",
          "rules": [
            { "field": "age", "operator": "greaterThan", "value": 55 },
            { "field": "riskToleranceTitle", "operator": "equals", "value": "Bajo" }
          ]
        },
        "stepId": "conservativeInvestment"
      }
    ],
    "default": "balancedInvestment"
  }
}
```

### Ejemplo 3: Con Contexto Externo

```json
{
  "id": "checkEligibility",
  "type": "message",
  "systemMessage": "Verificando elegibilidad...",
  "next": {
    "conditional": [
      {
        "conditions": {
          "operator": "and",
          "rules": [
            { "field": "external.hasActiveAccount", "operator": "equals", "value": true },
            { "field": "amount", "operator": "greaterThan", "value": 50000 }
          ]
        },
        "stepId": "premiumUpgrade"
      },
      {
        "condition": {
          "field": "external.userTier",
          "operator": "equals",
          "value": "vip"
        },
        "stepId": "vipFlow"
      }
    ],
    "default": "standardFlow"
  }
}
```

## Configuración en ContentView

```swift
let externalContext: [String: Any] = [
    "hasActiveAccount": true,
    "countryCode": "CO",
    "userTier": "premium",
    "creditScore": 750,
    "featureFlags": ["newUI": true, "betaFeatures": false]
]

engine = StepEngine(provider: provider, externalContext: externalContext)
```

## Tips y Mejores Prácticas

### ✅ DO

1. **Usar condiciones para lógica compleja**
   ```json
   "conditional": [
     { "conditions": { "operator": "and", ... }}
   ]
   ```

2. **Siempre incluir `default`**
   ```json
   "next": {
     "conditional": [...],
     "default": "fallbackStep"
   }
   ```

3. **Validar campos generados automáticamente**
   ```json
   { "field": "investTargetTitle", ... }
   ```

4. **Usar prefijo `external.` para contexto externo**
   ```json
   { "field": "external.hasActiveAccount", ... }
   ```

### ❌ DON'T

1. **No usar múltiples niveles de anidación**
   ❌ No soportado: condiciones dentro de condiciones

2. **No asumir que un campo existe**
   ✅ Usa `exists` primero si no estás seguro

3. **No duplicar lógica**
   ❌ Usa `conditional` O `byChoiceId`, no ambos para lo mismo

## Debugging

Para ver qué condiciones se evalúan, el `StepEngine` imprime logs:

```
❌ [StepEngine] Error: Paso 'invalidStep' no encontrado en el flujo
```

Puedes agregar más logging en `ConditionEvaluator.evaluate()` si necesitas debug más detallado.

## Limitaciones Actuales

1. **No hay soporte para regex** - Usa `contains` para búsquedas de texto
2. **Sin expresiones matemáticas** - Solo comparaciones directas
3. **Sin funciones** - No puedes usar `length()`, `toUpperCase()`, etc.
4. **Sin referencias entre campos** - No puedes comparar `field1` con `field2`

Para necesidades más complejas, considera crear un `ChatEngine` personalizado en lugar de usar JSON.
