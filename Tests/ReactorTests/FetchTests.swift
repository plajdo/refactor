import XCTest
@_spi(ReactorExperimental) import Reactor

@available(iOS 17.0, macOS 14.0, *)
final class FetchTests: XCTestCase {

    @MainActor func testCancelledFetchResetsToIdle() async {
        let model = FetchModel()

        await model.send(action: .cancel)

        XCTAssertEqual(model.state.transitions, [.loading, .idle])
    }

    @MainActor func testSuccessStoresFetchedValue() async {
        let model = FetchModel()

        await model.send(action: .success)

        XCTAssertEqual(model.state.transitions, [.loading, .success(42)])
    }

    @MainActor func testFailureStoresThrownError() async {
        let model = FetchModel()

        await model.send(action: .failure)

        XCTAssertEqual(model.state.transitions, [.loading, .failure(.failed)])
    }

    @MainActor func testUpdatingPreservesPreviousValueUntilCompletion() async {
        let model = FetchModel()
        model.state.fetching = .success(41)

        await model.send(action: .update)

        XCTAssertEqual(model.state.transitions, [.success(41), .success(43)])
    }

}

private enum FetchFixtureError: Error { case failed }

@MainActor private final class FetchModel: Reactor {
    typealias Event = Reactor::Event<Action, Mutation, Destination>
    enum Action: Sendable { case success, failure, update, cancel }
    typealias Mutation = Never
    typealias Destination = Never
    var destination: Never?

    @MainActor final class State {
        var transitions: [DataFetchingState<Int, FetchFixtureError>] = []
        var fetching: DataFetchingState<Int, FetchFixtureError> = .idle {
            didSet { transitions.append(fetching) }
        }
    }

    static func makeLogger() -> (any ReactorLogger)? { nil }
    func makeInitialState() -> State { State() }

    func reduce(state: inout State, event: Event) {
        switch event.kind {
        case .action(.success):
            fetch(event, \.fetching) { () throws(FetchFixtureError) in 42 }
        case .action(.failure):
            fetch(event, \.fetching) { () throws(FetchFixtureError) in throw .failed }
        case .action(.update):
            fetch(event, updating: \.fetching) { () throws(FetchFixtureError) in 43 }
        case .action(.cancel):
            fetch(event, \.fetching, eventHandler: self.makeCancelledHandler())
        default:
            break
        }
    }

    private func makeCancelledHandler() -> @Sendable () async throws(FetchFixtureError) -> Int {
        // The autoclosure factory executes in the fetch task before its detached handler.
        withUnsafeCurrentTask { $0?.cancel() }
        return { 99 }
    }
}
