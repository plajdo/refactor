//
//  EventSource.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

/// Description of an event and its parameters.
///
/// Use `@EventSource` macro to synthesize conformance for an enum.
public protocol EventSource: Sendable {

    typealias Metadata = [String: any Sendable]

    var caseName: String { get }
    var caseParameters: Metadata { get }

}
