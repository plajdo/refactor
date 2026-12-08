import SwiftSyntaxMacros
import SwiftSyntaxMacrosTestSupport
import XCTest
@testable import ReactorMacros

final class EventSourceMacroTests: XCTestCase {

    func testOnlyEnum() {
        assertMacroExpansion(
            "@EventSource struct Action {}",
            expandedSource: "struct Action {}",
            diagnostics: [DiagnosticSpec(message: "@EventSource cannot synthesize conformance for non-enum declarations.", line: 1, column: 1)],
            macros: ["EventSource": EventSourceMacro.self]
        )
    }

    func testExistingCaseNameProperty() {
        assertMacroExpansion(
            """
            @EventSource enum Action {
                var caseName: String { "custom" }
            }
            """,
            expandedSource: """
            enum Action {
                var caseName: String { "custom" }
            }
            """,
            diagnostics: [DiagnosticSpec(message: "@EventSource cannot synthesize 'caseName' because the property already exists.", line: 2, column: 5)],
            macros: ["EventSource": EventSourceMacro.self]
        )
    }

    func testDebugPropertyConflict() {
        assertMacroExpansion(
            """
            @EventSource enum Action {
                #if DEBUG
                var caseParameters: [String: Int] { [:] }
                #endif
            }
            """,
            expandedSource: """
            enum Action {
                #if DEBUG
                var caseParameters: [String: Int] { [:] }
                #endif
            }
            """,
            diagnostics: [DiagnosticSpec(message: "@EventSource cannot synthesize 'caseParameters' because the property already exists.", line: 3, column: 5)],
            macros: ["EventSource": EventSourceMacro.self]
        )
    }

    func testMultipleCasesMatchingName() {
        assertMacroExpansion(
            """
            @EventSource enum Action {
                case load(id: Int)
                case load(name: String)
            }
            """,
            expandedSource: """
            enum Action {
                case load(id: Int)
                case load(name: String)
            }
            """,
            diagnostics: [DiagnosticSpec(message: "@EventSource cannot synthesize overloaded case names.", line: 3, column: 10)],
            macros: ["EventSource": EventSourceMacro.self]
        )
    }

    func testMultipleCasesMatchingNameDebug() {
        assertMacroExpansion(
            """
            @EventSource enum Action {
                case load(id: Int)
                #if DEBUG
                case load(name: String)
                #endif
            }
            """,
            expandedSource: """
            enum Action {
                case load(id: Int)
                #if DEBUG
                case load(name: String)
                #endif
            }
            """,
            diagnostics: [DiagnosticSpec(message: "@EventSource cannot synthesize overloaded case names.", line: 4, column: 10)],
            macros: ["EventSource": EventSourceMacro.self]
        )
    }

    func testAvailabilityCondition() {
        assertMacroExpansion(
            """
            @EventSource enum Action {
                @available(macOS 15, *) case load
            }
            """,
            expandedSource: """
            enum Action {
                @available(macOS 15, *) case load
            }
            """,
            diagnostics: [DiagnosticSpec(message: "@EventSource cannot synthesize conformance for enums with availability on individual cases.", line: 2, column: 5)],
            macros: ["EventSource": EventSourceMacro.self]
        )
    }

}
