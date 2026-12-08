//
//  EventSourceMacro.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct EventSourceMacro: ExtensionMacro {

    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo protocols: [TypeSyntax],
        in context: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumeration = declaration.as(EnumDeclSyntax.self) else {
            throw failure("@EventSource cannot synthesize conformance for non-enum declarations.", at: declaration)
        }

        try validate(enumeration.memberBlock.members)

        let visibility = enumeration.modifiers
            .first(where: { ["public", "package"].contains($0.name.text) })
            .map { $0.name.text + " " } ?? ""

        let availability = enumeration.attributes.compactMap { element -> String? in
            guard let attribute = element.as(AttributeSyntax.self) else {
                return nil
            }
            guard attribute.attributeName.trimmedDescription == "available" else {
                return nil
            }
            return attribute.trimmedDescription
        }.joined(separator: "\n")

        let nameCases = render(enumeration.memberBlock.members, parameters: false)
        let parameterCases = render(enumeration.memberBlock.members, parameters: true)

        let result = DeclSyntax(stringLiteral: """
        \(availability)
        extension \(type.trimmedDescription): Reactor::EventSource {
            \(visibility)var caseName: Swift.String {
                switch self {
                \(nameCases)
                }
            }

            \(visibility)var caseParameters: Reactor::EventSource.Metadata {
                switch self {
                \(parameterCases)
                }
            }
        }
        """)

        return [result.cast(ExtensionDeclSyntax.self)]
    }

    private static func validate(_ members: MemberBlockItemListSyntax, inheritedNames: Set<String> = []) throws {
        var names = inheritedNames

        // All unconditional declarations coexist with every nested branch,
        // regardless of whether they appear before or after the directive.
        for member in members {
            if let cases = member.decl.as(EnumCaseDeclSyntax.self) {
                if cases.attributes.contains(where: {
                    $0.as(AttributeSyntax.self)?.attributeName.trimmedDescription == "available"
                }) {
                    throw failure("@EventSource cannot synthesize conformance for enums with availability on individual cases.", at: cases)
                }

                for element in cases.elements {
                    guard names.insert(element.name.text).inserted else {
                        throw failure("@EventSource cannot synthesize overloaded case names.", at: element)
                    }
                }
            }

            if let variable = member.decl.as(VariableDeclSyntax.self),
               !variable.modifiers.contains(where: { ["static", "class"].contains($0.name.text) }) {
                for binding in variable.bindings {
                    if let name = binding.pattern.as(IdentifierPatternSyntax.self)?.identifier.text,
                       ["caseName", "caseParameters"].contains(name) {
                        throw failure("@EventSource cannot synthesize '\(name)' because the property already exists.", at: variable)
                    }
                }
            }
        }

        for member in members {
            if let conditional = member.decl.as(IfConfigDeclSyntax.self) {
                for clause in conditional.clauses {
                    if let nested = clause.elements?.as(MemberBlockItemListSyntax.self) {
                        try validate(nested, inheritedNames: names)
                    }
                }
            }
        }
    }

    private static func render(_ members: MemberBlockItemListSyntax, parameters: Bool) -> String {
        members.flatMap { member -> [String] in
            if let cases = member.decl.as(EnumCaseDeclSyntax.self) {
                return cases.elements.map { element in
                    let identifier = element.name.trimmedDescription
                    let name = String(identifier.filter { $0 != "`" })
                    let values = Array(element.parameterClause?.parameters ?? [])
                    guard parameters else { return "case .\(identifier): return \(literal(name))" }
                    guard !values.isEmpty else { return "case .\(identifier): return [:]" }
                    let pattern = values.enumerated().map { index, value in
                        let label = value.firstName?.text
                        let prefix = label.map { $0 == "_" ? "" : "\($0): " } ?? ""
                        return "\(prefix)value\(index)"
                    }.joined(separator: ", ")
                    let entries = values.enumerated().map { index, value in
                        let label = value.firstName.map { String($0.text.filter { $0 != "`" }) }
                        let key = label.flatMap { $0 == "_" ? nil : $0 } ?? String(index)
                        return "\(literal(key)): value\(index) as any Swift.Sendable"
                    }.joined(separator: ", ")
                    return "case let .\(identifier)(\(pattern)): return [\(entries)]"
                }
            }

            if let conditional = member.decl.as(IfConfigDeclSyntax.self) {
                var result = conditional.clauses.flatMap { clause -> [String] in
                    let condition = clause.condition.map { " \($0.trimmedDescription)" } ?? ""
                    let header = clause.poundKeyword.text + condition
                    let body = clause.elements?.as(MemberBlockItemListSyntax.self).map {
                        render($0, parameters: parameters)
                    } ?? ""
                    return [header, body]
                }
                result.append("#endif")
                return result
            }
            return []
        }.joined(separator: "\n")
    }

    private static func literal(_ value: String) -> String {
        StringLiteralExprSyntax(content: value).description
    }

    private static func failure(_ message: String, at node: some SyntaxProtocol) -> DiagnosticsError {
        DiagnosticsError(diagnostics: [Diagnostic(node: Syntax(node), message: EventSourceDiagnostic(message: message))])
    }

}

private struct EventSourceDiagnostic: DiagnosticMessage {

    let message: String

    var diagnosticID: MessageID {
        MessageID(domain: "Reactor.EventSource", id: "invalidDeclaration")
    }

    var severity: DiagnosticSeverity {
        .error
    }

}
