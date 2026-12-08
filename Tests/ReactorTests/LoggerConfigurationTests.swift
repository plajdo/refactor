import XCTest
import Reactor

final class LoggerConfigurationTests: XCTestCase {

    @MainActor func testLoggerFactoryIsLazyAndSharedPerType() {
        let first = ConfiguredLoggerModel()
        let second = ConfiguredLoggerModel()
        XCTAssertEqual(ConfiguredLoggerModel.factoryCalls, 0)
        let firstLogger = type(of: first).logger as? TestReactorLogger
        let secondLogger = type(of: second).logger as? TestReactorLogger
        XCTAssertNotNil(firstLogger)
        XCTAssertTrue(firstLogger === secondLogger)
        XCTAssertEqual(ConfiguredLoggerModel.factoryCalls, 1)
        XCTAssertFalse(firstLogger === OtherLoggerModel.logger as? TestReactorLogger)
    }

    @MainActor func testNilLoggerIsCached() {
        XCTAssertNil(DisabledLoggerModel.logger)
        XCTAssertNil(DisabledLoggerModel.logger)
        XCTAssertEqual(DisabledLoggerModel.factoryCalls, 1)
    }

    @MainActor func testDisabledLoggerDoesNotEvaluateEventDescription() {
        let model = UndescribedModel()
        model.send(action: .update)
        XCTAssertEqual(model.state, 1)
    }

}

@MainActor private protocol ConfigurationModel: Reactor where Action == Never, Mutation == Never, Destination == Never, State == Int {}

private extension ConfigurationModel {
    func makeInitialState() -> Int { 0 }
    func reduce(state: inout Int, event: Event) {}
}

private final class ConfiguredLoggerModel: ConfigurationModel {
    typealias Action = Never
    typealias Mutation = Never
    typealias Destination = Never
    typealias State = Int
    var destination: Never?
    static var factoryCalls = 0

    static func makeLogger() -> (any ReactorLogger)? {
        factoryCalls += 1
        return TestReactorLogger()
    }
}

private final class OtherLoggerModel: ConfigurationModel {
    typealias Action = Never
    typealias Mutation = Never
    typealias Destination = Never
    typealias State = Int
    var destination: Never?

    static func makeLogger() -> (any ReactorLogger)? { TestReactorLogger() }
}

private final class DisabledLoggerModel: ConfigurationModel {
    typealias Action = Never
    typealias Mutation = Never
    typealias Destination = Never
    typealias State = Int
    var destination: Never?
    static var factoryCalls = 0

    static func makeLogger() -> (any ReactorLogger)? {
        factoryCalls += 1
        return nil
    }
}

@MainActor private final class UndescribedModel: Reactor {
    typealias Event = Reactor::Event<Action, Mutation, Destination>
    enum Action: EventSource {
        case update
        var caseName: String { fatalError("A disabled logger must not inspect the event") }
        var caseParameters: EventSource.Metadata { fatalError("A disabled logger must not inspect parameters") }
    }
    typealias Mutation = Never
    typealias Destination = Never
    var destination: Never?
    static func makeLogger() -> (any ReactorLogger)? { nil }
    func makeInitialState() -> Int { 0 }
    func reduce(state: inout Int, event: Event) { state += 1 }
}

private final class TestReactorLogger: ReactorLogger {
    func logReactorEvent(
        _ message: Any,
        reactorName: String,
        level: LogLevel,
        metadata: EventSource.Metadata,
        codeLocation: CodeLocationIdentifier
    ) {}
}
