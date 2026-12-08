//
//  LogContext.swift
//  refactor
//
//  Created by Filip Šašala on 08/12/2026.
//

@MainActor internal protocol LogContextProviding: AnyObject {

    var _logContext: LogContext { get }

}

// MARK: - Log context

@MainActor internal struct LogContext {

    let reactorName: String
    let logger: (any ReactorLogger)?

    init<R: Reactor>(_ reactor: R) {
        if let provider = reactor as? any LogContextProviding {
            self = provider._logContext
        } else {
            let concreteType = type(of: reactor)
            reactorName = String(describing: concreteType)
            logger = concreteType.logger
        }
    }

    func log(
        _ message: String,
        level: LogLevel,
        metadata: EventSource.Metadata = [:],
        codeLocation: CodeLocationIdentifier
    ) {
        logger?.logReactorEvent(
            message,
            reactorName: reactorName,
            level: level,
            metadata: metadata,
            codeLocation: codeLocation
        )
    }

}

// MARK: - Helpers

internal extension LogContext {

    func log<A, M, D>(_ event: Event<A, M, D>) {
        guard logger != nil else { return }
        let description = describe(event)
        log(description.name, level: .trace, metadata: description.source?.caseParameters ?? [:], codeLocation: event.codeLocation)
    }

    func log(
        _ outcome: String,
        operation: String,
        level: LogLevel,
        metadata: EventSource.Metadata = [:],
        codeLocation: CodeLocationIdentifier
    ) {
        guard logger != nil else { return }
        log("\(operation):\(codeLocation.line) \(outcome)", level: level, metadata: metadata, codeLocation: codeLocation)
    }

    func log<A, M, D>(
        _ outcome: String,
        operation: String,
        event: Event<A, M, D>,
        level: LogLevel,
        metadata: EventSource.Metadata = [:],
        codeLocation: CodeLocationIdentifier
    ) {
        guard logger != nil else { return }
        log(outcome, operation: "\(describe(event).name).\(operation)", level: level, metadata: metadata, codeLocation: codeLocation)
    }

}

// MARK: - Private

private extension LogContext {

    func describe<A, M, D>(_ event: Event<A, M, D>) -> (name: String, source: (any EventSource)?) {
        switch event.kind {
            case .action(let value):
            describeSource(value, kind: "action")
            case .mutation(let value):
            describeSource(value, kind: "mutation")
            case .destination(let value?):
            describeSource(value, kind: "destination")
            case .destination(nil):
            ("destination.nil", nil)
        }
    }

    func describeSource<T: Sendable>(_ value: T, kind: String) -> (name: String, source: (any EventSource)?) {
        let source = value as? any EventSource
        let name = source?.caseName ?? String(describing: T.self)
        return ("\(kind).\(name)", source)
    }

}
