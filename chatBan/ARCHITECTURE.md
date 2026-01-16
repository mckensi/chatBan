# Arquitectura del Chat (chatBan)

Este documento describe cómo se conectan las piezas principales del chat: vistas, view model, motor (engine), registro de renderers y renderers de prompts.

## Resumen

- ContentView configura todo: crea el PromptRendererRegistry, registra los renderers por “case” y construye el ExampleInvestmentFlowEngine y el ChatViewModel.
- ChatViewModel orquesta el flujo: mantiene el historial de mensajes y el prompt actual, interactúa con el engine y resuelve el renderer apropiado.
- ChatView muestra el timeline de mensajes y, si hay un prompt activo, pide al registry el renderer para dibujar la UI de entrada.
- PromptRendererRegistry mapea el “case” del PromptKind a un renderer (TextInput, MultipleChoice, Date).
- Renderers producen vistas SwiftUI que capturan la entrada del usuario y llaman a submit.
- ExampleInvestmentFlowEngine implementa la lógica del flujo (estados, mensajes y prompts).

---

## Diagrama de Secuencia

```mermaid
sequenceDiagram
    autonumber
    participant CV as ContentView
    participant REG as PromptRendererRegistry
    participant ENG as ExampleInvestmentFlowEngine
    participant VM as ChatViewModel
    participant VIEW as ChatView
    participant RDR as Prompt Renderers

    CV->>REG: register(.textInput -> TextInputRenderer)<br/>register(.multipleChoice -> MultipleChoiceRenderer)<br/>register(.date -> DatePickerRenderer)
    CV->>ENG: init()
    CV->>VM: init(engine: ENG, registry: REG)
    VM->>ENG: start()
    ENG-->>VM: ("Hola… ¿Cómo te llamas?", .textInput)
    VM-->>VIEW: messages + currentPrompt = .textInput
    VIEW->>REG: resolve(kind: .textInput)
    REG-->>VIEW: TextInputRenderer
    VIEW->>RDR: makeView(kind: .textInput, submit:)
    RDR-->>VIEW: TextField + Enviar
    VIEW->>VM: submit("Daniel")
    VM-->>VIEW: append user message "Daniel"
    VM->>ENG: handleResponse("Daniel")
    ENG-->>VM: ("Encantado… ¿Riesgo?", .multipleChoice)
    VM-->>VIEW: append system message + currentPrompt = .multipleChoice
    VIEW->>REG: resolve(kind: .multipleChoice)
    REG-->>VIEW: MultipleChoiceRenderer
    VIEW->>RDR: makeView(kind: .multipleChoice, submit:)
    RDR-->>VIEW: Opciones + Confirmar
    VIEW->>VM: submit(UUID/Set<UUID>)
    VM-->>VIEW: append user message con títulos
    VM->>ENG: handleResponse(selection)
    ENG-->>VM: ("Perfecto… ¿fecha?", .date)
    VM-->>VIEW: append system message + currentPrompt = .date
    VIEW->>REG: resolve(kind: .date)
    REG-->>VIEW: DatePickerRenderer
    VIEW->>RDR: makeView(kind: .date, submit:)
    RDR-->>VIEW: DatePicker + Enviar
    VIEW->>VM: submit(Date)
    VM-->>VIEW: append user message con fecha
    VM->>ENG: handleResponse(Date)
    ENG-->>VM: ("Gracias… ¡Flujo completado!", nil)
    VM-->>VIEW: append system message + currentPrompt = nil
