//
//  ReactorPlugin.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

import SwiftCompilerPlugin
import SwiftSyntaxMacros

@main struct ReactorPlugin: CompilerPlugin {

    let providingMacros: [Macro.Type] = [EventSourceMacro.self]

}
