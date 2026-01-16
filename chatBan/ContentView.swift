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
        if let provider = try? ExampleStepProvider(jsonFileName: "flow_example", bundle: .main) {
            print("Usando StepEngine con JSON")
            engine = StepEngine(provider: provider)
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
