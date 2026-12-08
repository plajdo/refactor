//
//  SubscriptionRegistry.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

/// All subscription tasks for a Reactor.
/// Cancelled tasks are valid and are kept too.
@MainActor internal struct SubscriptionRegistry {

    private var tasks: Set<AnyTask> = []

    var isEmpty: Bool {
        tasks.isEmpty
    }

    mutating func insert<S, E>(_ task: Task<S, E>) {
        tasks.insert(task.eraseToAnyTask)
    }

    func cancelAll() {
        for task in tasks {
            task.cancel()
        }
    }

}
