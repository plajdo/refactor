//
//  Identifier.swift
//  refactor
//
//  Created by Filip Šašala on 27/08/2024.
//

// MARK: - Identifier

public protocol Identifier: AnyObject, Identifiable, Equatable, Hashable {}

public extension Identifier {

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.id == rhs.id
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

}

// MARK: - Code location identifier

public final class CodeLocationIdentifier: Identifier, Sendable {

    public let id: String

    public let file: StaticString
    public let line: UInt
    public let column: UInt
    public let functionName: String

    public init(
        _ file: StaticString = #file,
        _ line: UInt = #line,
        _ column: UInt = #column,
        functionName: String = #function
    ) {
        self.id = "\(file):\(line):\(column)"
        self.file = file
        self.line = line
        self.column = column
        self.functionName = functionName
    }

}
