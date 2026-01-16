//
//  ContentView.swift
//  chatBan
//
//  Created by Daniel Murcia on 22/10/25.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var viewModel: ChatViewModel
    private let registry: PromptRendererRegistry

    init() {
        // Build registry once
        let registry = PromptRendererRegistry()
        registry.register(caseKey: registry.key(for: .multipleChoice(choices: [], allowsMultiple: false, layout: .list, persistInTimeline: false)),
                          renderer: AnyPromptRenderer(MultipleChoiceRenderer()))
        registry.register(caseKey: registry.key(for: .date(range: nil)),
                          renderer: AnyPromptRenderer(DatePickerRenderer()))
        registry.register(caseKey: registry.key(for: .textInput(placeholder: nil, keyboard: .default)),
                          renderer: AnyPromptRenderer(TextInputRenderer()))
        self.registry = registry

        // Build engine: usa StepEngine si flow_example.json existe en el bundle;
        // si no, cae al ExampleInvestmentFlowEngine.
        let engine: ChatEngine

        // Crear y configurar ConditionRegistry
        let conditionRegistry = ConditionRegistry()
        conditionRegistry.registerBuiltInConditions()

        // Registrar condiciones personalizadas de tu app
        conditionRegistry.register("isLongTermInvestment") { context, _ in
            guard let startDate = context["startDate", as: Date.self] else { return false }
            let oneYearFromNow = Calendar.current.date(byAdding: .year, value: 1, to: Date()) ?? Date()
            return startDate > oneYearFromNow
        }

        conditionRegistry.register("isHighValueInvestment") { context, _ in
            guard let amountString = context["amount", as: String.self],
                  let amount = Double(amountString) else { return false }
            return amount > 100000
        }

        if let provider = try? ExampleStepProvider(jsonFileName: "flow_example", bundle: .main, conditionRegistry: conditionRegistry) {
            print("Usando StepEngine con JSON")

            // Ejemplo de contexto externo (normalmente vendría del backend o configuración)
            let externalContext: [String: Any] = [
                "hasActiveAccount": true,
                "countryCode": "CO",
                "userTier": "premium",
                "featureFlags": ["multiSelect": true, "advancedOptions": false]
            ]

            engine = StepEngine(provider: provider, externalContext: externalContext, conditionRegistry: conditionRegistry)
        } else {
            print("Cayendo a ExampleInvestmentFlowEngine")
            engine = ExampleInvestmentFlowEngine()
        }

        _viewModel = StateObject(wrappedValue: ChatViewModel(engine: engine, registry: registry))
    }

    var body: some View {
        ChatView(viewModel: viewModel)
    }
}

#Preview {
    ContentView()
}
