//
//  FetchRegistry.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

/// Track fetch tasks without changing their execution or result ordering.
@MainActor internal struct FetchRegistry {

    struct Registration: Hashable {

        fileprivate let target: AnyKeyPath
        fileprivate let sequence: UInt64

    }

    private var lastIssuedID: UInt64 = 0
    private var tasks: [Registration: Task<Void, Never>] = [:]

    var isEmpty: Bool {
        tasks.isEmpty
    }

    mutating func makeRegistration(for target: AnyKeyPath) -> Registration {
        lastIssuedID += 1
        return Registration(target: target, sequence: lastIssuedID)
    }

    mutating func insert(_ task: Task<Void, Never>, for registration: Registration) {
        tasks[registration] = task
    }

    mutating func remove(_ registration: Registration) {
        tasks.removeValue(forKey: registration)
    }

}
