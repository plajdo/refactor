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
        fileprivate let protected: Bool

    }

    private var lastIssuedId: UInt64 = 0
    private var tasks: [Registration: Task<Void, Never>] = [:]
    private var minimumSequence: [AnyKeyPath: UInt64] = [:]

    var isEmpty: Bool {
        tasks.isEmpty
    }

    mutating func makeRegistration(for target: AnyKeyPath, protected: Bool) -> Registration {
        lastIssuedId += 1
        return Registration(target: target, sequence: lastIssuedId, protected: protected)
    }

    mutating func start(registration: Registration, updating: Bool) -> [Task<Void, Never>] {
        guard registration.protected, !updating else {
            return []
        }

        minimumSequence[registration.target] = registration.sequence
        return tasks(olderThan: registration)
    }

    mutating func insert(_ task: Task<Void, Never>, for registration: Registration) {
        tasks[registration] = task
    }

    func canApplyResult(for registration: Registration) -> Bool {
        guard registration.protected else {
            return true
        }

        return registration.sequence >= minimumSequence[registration.target, default: 0]
    }

    mutating func acceptResult(for registration: Registration) -> [Task<Void, Never>]? {
        guard registration.protected else { return [] }
        guard canApplyResult(for: registration) else { return nil }

        minimumSequence[registration.target] = registration.sequence
        return tasks(olderThan: registration)
    }

    mutating func remove(_ registration: Registration) {
        tasks.removeValue(forKey: registration)

        // no other task for this target
        if !tasks.keys.contains(where: { $0.target == registration.target }) {
            minimumSequence.removeValue(forKey: registration.target)
        }
    }

    private func tasks(olderThan registration: Registration) -> [Task<Void, Never>] {
        tasks.compactMap { candidate, task in
            guard candidate.protected,
                  candidate.target == registration.target,
                  candidate.sequence < registration.sequence
            else {
                return nil
            }

            return task
        }
    }

}
