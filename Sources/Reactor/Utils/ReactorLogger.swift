//
//  ReactorLogger.swift
//  refactor
//
//  Created by Matus Klasovity on 09/06/2025.
//

import Foundation

public enum LogLevel: Equatable, Sendable {
    
    case trace
    case debug
    case warning
    case error
    
}

public protocol ReactorLogger: Sendable {
    
    func logReactorEvent(
        _ message: Any,
        reactorName: String,
        level: LogLevel,
        metadata: EventSource.Metadata,
        codeLocation: CodeLocationIdentifier
    )
        
}

// we need default implementation, otherwise Swift
// optimizes out the protocol for some reason
public struct PrintReactorLogger: ReactorLogger {
    
    public func logReactorEvent(
        _ message: Any,
        reactorName: String,
        level: LogLevel,
        metadata: EventSource.Metadata,
        codeLocation: CodeLocationIdentifier
    ) {
        print("\(reactorName) - \(message)")
    }
    
}
