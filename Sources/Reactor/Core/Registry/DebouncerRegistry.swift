//
//  DebouncerRegistry.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

/// Cache one debouncer per source code location during entire lifecycle of a Reactor.
@MainActor internal struct DebouncerRegistry {

    private var debouncers: [DebouncerIdentifier: Any] = [:]

    mutating func getOrCreate<Value: Sendable>(
        for identifier: DebouncerIdentifier,
        create: () -> Debouncer<Value>
    ) -> Debouncer<Value> {
        if let debouncer = debouncers[identifier] as? Debouncer<Value> {
            return debouncer
        }

        let debouncer = create()
        debouncers[identifier] = debouncer
        return debouncer
    }

}
