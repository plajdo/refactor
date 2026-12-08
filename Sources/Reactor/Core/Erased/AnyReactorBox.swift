//
//  AnyReactorBox.swift
//  refactor
//
//  Created by Filip Šašala on 01/10/2025.
//

/// `AnyReactor` box which forwards calls to concrete implementation of `base` Reactor.
@MainActor internal final class AnyReactorBox<Base: Reactor>: AnyReactorBoxProtocol {

    typealias Action = Base.Action
    typealias Destination = Base.Destination
    typealias State = Base.State

    private let base: Base

    init(_ base: Base) {
        self.base = base
    }

    var state: Base.State {
        get { base.state }
        set { base.state = newValue }
    }

    var destination: Base.Destination? {
        get { base.destination }
    }

    var _logContext: LogContext {
        LogContext(base)
    }

    func makeInitialState() -> Base.State {
        base.makeInitialState()
    }

    func transform() {
        base.transform()
    }

    func send(action: Base.Action, codeLocation: CodeLocationIdentifier) {
        base._send(action: action, codeLocation: codeLocation)
    }

    func send(action: Base.Action, codeLocation: CodeLocationIdentifier) async {
        await base._send(action: action, codeLocation: codeLocation)
    }

    func send(destination: Base.Destination?, codeLocation: CodeLocationIdentifier) {
        base._send(destination: destination, codeLocation: codeLocation)
    }

    func reduceAny(state: inout Base.State, event: Event<Base.Action, AnyMutation, Base.Destination>) {
        let concreteEvent = event.castMutation { anyMutation in
            guard let concreteMutation = anyMutation.as(Base.Mutation.self) else {
                fatalError("Unexpected mutation type: \(type(of: anyMutation.enum)), expected \(Base.Mutation.self)")
            }
            return concreteMutation
        }

        base.reduce(state: &state, event: concreteEvent)
    }

}
