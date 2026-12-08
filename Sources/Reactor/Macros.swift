//
//  Macros.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

/// Synthesizes an event's case name and its original associated values.
@attached(extension, conformances: EventSource, names: named(caseName), named(caseParameters))
public macro EventSource() = #externalMacro(module: "ReactorMacros", type: "EventSourceMacro")