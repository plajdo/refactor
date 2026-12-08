//
//  Event.swift
//  refactor
//
//  Created by Filip Šašala on 27/08/2024.
//

// MARK: - Event

public final class Event<A, M, D>: Sendable where A: Sendable, M: Sendable, D: Sendable {

    public enum Kind: Sendable {
        case action(A)
        case mutation(M)
        case destination(D?)
    }

    internal let id: EventIdentifier
    internal let codeLocation: CodeLocationIdentifier

    public let kind: Event.Kind

    internal init(kind: Event.Kind, codeLocation: CodeLocationIdentifier) {
        self.id = EventIdentifier()
        self.kind = kind
        self.codeLocation = codeLocation
    }

    private init(id: EventIdentifier, action: A, codeLocation: CodeLocationIdentifier) {
        self.id = id
        self.kind = .action(action)
        self.codeLocation = codeLocation
    }

    private init(id: EventIdentifier, mutation: M, codeLocation: CodeLocationIdentifier) {
        self.id = id
        self.kind = .mutation(mutation)
        self.codeLocation = codeLocation
    }

    private init(id: EventIdentifier, destination: D?, codeLocation: CodeLocationIdentifier) {
        self.id = id
        self.kind = .destination(destination)
        self.codeLocation = codeLocation
    }

    // To be used from GoodCoordinator package
    convenience public init(
        destination: D?,
        file: StaticString = #file,
        line: UInt = #line,
        column: UInt = #column,
        functionName: String = #function
    ) {
        let codeLocation = CodeLocationIdentifier(file, line, column, functionName: functionName)
        self.init(kind: .destination(destination), codeLocation: codeLocation)
    }

}

// MARK: - Un-erase mutation

internal extension Event where M == AnyMutation {

    func castMutation<ConcreteMutation>(_ transform: (M) -> ConcreteMutation) -> Event<A, ConcreteMutation, D> {
        switch kind {
        case .action(let action):
            return Event<A, ConcreteMutation, D>(id: id, action: action, codeLocation: codeLocation)

        case .mutation(let mutation):
            return Event<A, ConcreteMutation, D>(id: id, mutation: transform(mutation), codeLocation: codeLocation)

        case .destination(let destination):
            return Event<A, ConcreteMutation, D>(id: id, destination: destination, codeLocation: codeLocation)
        }
    }

}

// MARK: - Event identifier

internal final class EventIdentifier: Identifier, Sendable {}
