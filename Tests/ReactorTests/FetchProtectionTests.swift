import XCTest
@_spi(ReactorExperimental) import Reactor

@available(iOS 18.0, macOS 15.0, *)
final class FetchProtectionTests: XCTestCase {

    @MainActor func testLoadingFetchIgnoresOlderResultAfterNewerCompletes() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model)
        let second = await start(2, on: model)

        await model.gate.complete(2, with: .success(2))
        await finish(second)
        await model.gate.complete(1, with: .success(1))
        await finish(first)

        XCTAssertEqual(model.state.transitions, [.loading, .success(2)])
    }

    @MainActor func testUpdatingFetchAllowsOlderResultUntilNewerCompletes() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let second = await start(2, on: model, mode: .updating)

        await model.gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.success(1)])

        await model.gate.complete(2, with: .success(2))
        await finish(second)
        XCTAssertEqual(model.state.transitions, [.success(1), .success(2)])
    }

    @MainActor func testUpdatingFetchKeepsNewerResultWhenOlderFinishesLast() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let second = await start(2, on: model, mode: .updating)

        await model.gate.complete(2, with: .success(2))
        await finish(second)
        await model.gate.complete(1, with: .success(1))
        await finish(first)

        XCTAssertEqual(model.state.transitions, [.success(2)])
    }

    @MainActor func testMiddleUpdatingResultBlocksOldestWhileNewestIsPending() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let middle = await start(2, on: model, mode: .updating)
        let newest = await start(3, on: model, mode: .updating)

        await model.gate.complete(2, with: .success(2))
        await finish(middle)
        await model.gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.success(2)])

        await model.gate.complete(3, with: .success(3))
        await finish(newest)
        XCTAssertEqual(model.state.transitions, [.success(2), .success(3)])
    }

    @MainActor func testLoadingStartInvalidatesAnOlderUpdatingFetch() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let second = await start(2, on: model)

        await model.gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.loading])

        await model.gate.complete(2, with: .success(2))
        await finish(second)
        XCTAssertEqual(model.state.transitions, [.loading, .success(2)])
    }

    @MainActor func testUpdatingStartKeepsAnOlderLoadingFetchEligible() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model)
        let second = await start(2, on: model, mode: .updating)

        await model.gate.complete(1, with: .success(1))
        await finish(first)
        await model.gate.complete(2, with: .success(2))
        await finish(second)

        XCTAssertEqual(model.state.transitions, [.loading, .success(1), .success(2)])
    }

    @MainActor func testSupersessionCancelsOlderFetchWithoutResettingNewerState() async {
        let cancelled = expectation(description: "Older fetch cancelled")
        let gate = FetchGate(onCancel: { id in
            if id == 1 { cancelled.fulfill() }
        })
        let model = ProtectedFetchModel(gate: gate)
        let first = await start(1, on: model)
        let second = await start(2, on: model)

        await fulfillment(of: [cancelled], timeout: 2)
        await gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.loading])

        await gate.complete(2, with: .success(2))
        await finish(second)
        XCTAssertEqual(model.state.fetching.successValue, 2)
    }

    @MainActor func testNewerFailureBlocksOlderUpdatingSuccess() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let second = await start(2, on: model, mode: .updating)

        await model.gate.complete(2, with: .failure(FetchProtectionError.failed))
        await finish(second)
        await model.gate.complete(1, with: .success(1))
        await finish(first)

        XCTAssertEqual(model.state.fetching.errorValue as? FetchProtectionError, .failed)
    }

    @MainActor func testOlderFailureCannotReplaceNewerLoadingState() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model)
        let second = await start(2, on: model)

        await model.gate.complete(1, with: .failure(FetchProtectionError.failed))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.loading])

        await model.gate.complete(2, with: .success(2))
        await finish(second)
    }

    @MainActor func testProtectionCanBeDisabledForBothUpdatingModes() async {
        for updating in [false, true] {
            let model = ProtectedFetchModel()
            let first = await start(1, on: model, mode: .unprotected(updating))
            let second = await start(2, on: model, mode: .unprotected(updating))
            await model.gate.complete(2, with: .success(2))
            await finish(second)
            await model.gate.complete(1, with: .success(1))
            await finish(first)
            if updating {
                XCTAssertEqual(model.state.transitions, [.success(2), .success(1)])
            } else {
                XCTAssertEqual(model.state.transitions, [.loading, .success(2), .success(1)])
            }
        }
    }

    @MainActor func testProtectedFetchLeavesUnprotectedOlderRequestRunning() async {
        let gate = FetchGate(onCancel: { _ in XCTFail("Unprotected work must not be cancelled") })
        let model = ProtectedFetchModel(gate: gate)
        let first = await start(1, on: model, mode: .unprotected(true))
        let second = await start(2, on: model)
        await gate.complete(2, with: .success(2))
        await finish(second)
        await gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.loading, .success(2), .success(1)])
    }

    @MainActor func testUnprotectedCompletionDoesNotInvalidateProtectedRequest() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let second = await start(2, on: model, mode: .unprotected(true))
        await model.gate.complete(2, with: .success(2))
        await finish(second)
        await model.gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.success(2), .success(1)])
    }

    @MainActor func testDifferentCallSitesShareProtectionForTheSameTarget() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model)
        let second = await start(2, on: model, mode: .otherSite)
        await model.gate.complete(2, with: .success(2))
        await finish(second)
        await model.gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.loading, .success(2)])
    }

    @MainActor func testDifferentTargetsRemainIndependent() async {
        let gate = FetchGate(onCancel: { _ in XCTFail("Independent targets must not cancel each other") })
        let model = ProtectedFetchModel(gate: gate)
        let first = await start(1, on: model)
        let second = await start(2, on: model, mode: .otherTarget)
        await gate.complete(2, with: .success(2))
        await finish(second)
        await gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.fetching.successValue, 1)
        XCTAssertEqual(model.state.other.successValue, 2)
    }

    @MainActor func testDifferentReactorsRemainIndependent() async {
        let gate = FetchGate(onCancel: { _ in XCTFail("Independent reactors must not cancel each other") })
        let firstModel = ProtectedFetchModel(gate: gate)
        let secondModel = ProtectedFetchModel(gate: gate)
        let first = await start(1, on: firstModel)
        let second = await start(2, on: secondModel)
        await gate.complete(2, with: .success(2))
        await finish(second)
        await gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(firstModel.state.fetching.successValue, 1)
        XCTAssertEqual(secondModel.state.fetching.successValue, 2)
    }

    @MainActor func testNewerCancellationBlocksOlderUpdatingResult() async {
        let model = ProtectedFetchModel()
        let first = await start(1, on: model, mode: .updating)
        let second = await start(2, on: model, mode: .cancelled)
        await model.gate.complete(2, with: .success(2))
        await finish(second)
        await model.gate.complete(1, with: .success(1))
        await finish(first)
        XCTAssertEqual(model.state.transitions, [.idle])
    }

    @MainActor func testMultipleFetchesFromOneEventCompleteWithTheNewestResult() async {
        let model = ProtectedFetchModel()
        let task = await start(2, on: model, mode: .pair)
        await model.gate.complete(1, with: .success(1))
        await model.gate.complete(2, with: .success(2))
        await finish(task)
        XCTAssertEqual(model.state.transitions, [.loading, .success(2)])
    }

    @MainActor func testFetchStartedByLoadingObserverKeepsItsResult() async {
        let model = ProtectedFetchModel()
        let started = expectation(description: "Reentrant fetch started")
        let received = expectation(description: "Reentrant result received")
        await model.gate.observeStart(2, with: started)
        var reentered = false
        model.state.onChange = { [weak model] state in
            if state.isLoading, !reentered {
                reentered = true
                model?.send(action: .load(2, .regular))
            }
            if state.successValue == 2 { received.fulfill() }
        }

        let task = Task { await model.send(action: .load(1, .regular)) }
        await fulfillment(of: [started], timeout: 2)
        await model.gate.complete(1, with: .success(1))
        await model.gate.complete(2, with: .success(2))
        await fulfillment(of: [received], timeout: 2)
        await finish(task)
        XCTAssertEqual(model.state.transitions, [.loading, .success(2)])
    }

    @MainActor private func start(
        _ id: Int,
        on model: ProtectedFetchModel,
        mode: ProtectedFetchModel.Mode = .regular
    ) async -> Task<Void, Never> {
        let started = expectation(description: "Fetch \(id) started")
        await model.gate.observeStart(id, with: started)
        let task = Task { await model.send(action: .load(id, mode)) }
        await fulfillment(of: [started], timeout: 2)
        return task
    }

    @MainActor private func finish(_ tasks: Task<Void, Never>...) async {
        let completed = tasks.map { _ in expectation(description: "Event completed") }
        for (task, completion) in zip(tasks, completed) {
            Task {
                await task.value
                completion.fulfill()
            }
        }
        await fulfillment(of: completed, timeout: 2)
        for task in tasks { task.cancel() }
    }

}

private enum FetchProtectionError: Error { case failed }

private actor FetchGate {
    private var continuations: [Int: CheckedContinuation<Int, any Error>] = [:]
    private var results: [Int: Result<Int, any Error>] = [:]
    private var starts: [Int: XCTestExpectation] = [:]
    private let onCancel: @Sendable (Int) -> Void

    init(onCancel: @escaping @Sendable (Int) -> Void = { _ in }) {
        self.onCancel = onCancel
    }

    func observeStart(_ id: Int, with expectation: XCTestExpectation) {
        starts[id] = expectation
    }

    func request(_ id: Int) async throws -> Int {
        let onCancel = self.onCancel
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                if let result = results.removeValue(forKey: id) {
                    continuation.resume(with: result)
                } else {
                    continuations[id] = continuation
                }
                starts.removeValue(forKey: id)?.fulfill()
            }
        } onCancel: {
            onCancel(id)
        }
    }

    func complete(_ id: Int, with result: Result<Int, any Error>) {
        if let continuation = continuations.removeValue(forKey: id) {
            continuation.resume(with: result)
        } else {
            results[id] = result
        }
    }
}

@MainActor private final class ProtectedFetchModel: Reactor {
    typealias Event = Reactor::Event<Action, Mutation, Destination>
    enum Mode: Sendable {
        case regular, updating, unprotected(Bool), otherTarget, otherSite, cancelled, pair
    }
    enum Action: Sendable { case load(Int, Mode) }
    typealias Mutation = Never
    typealias Destination = Never
    var destination: Never?
    let gate: FetchGate

    init(gate: FetchGate = FetchGate()) { self.gate = gate }
    static func makeLogger() -> (any ReactorLogger)? { nil }

    @MainActor final class State {
        var transitions: [DataFetchingState<Int, any Error>] = []
        var fetching: DataFetchingState<Int, any Error> = .success(0) {
            didSet {
                if oldValue != fetching { transitions.append(fetching) }
                onChange?(fetching)
            }
        }
        var other: DataFetchingState<Int, any Error> = .success(0)
        var onChange: ((DataFetchingState<Int, any Error>) -> Void)?
    }

    func makeInitialState() -> State { State() }

    func reduce(state: inout State, event: Event) {
        guard case .action(.load(let id, let mode)) = event.kind else { return }
        let gate = self.gate
        switch mode {
        case .regular:
            fetch(event, \.fetching) { try await gate.request(id) }
        case .updating:
            fetch(event, updating: \.fetching) { try await gate.request(id) }
        case .unprotected(let updating):
            fetch(event, \.fetching, updating: updating, protected: false) { try await gate.request(id) }
        case .otherTarget:
            fetch(event, \.other) { try await gate.request(id) }
        case .otherSite:
            fetch(event, \.fetching) { try await gate.request(id) }
        case .cancelled:
            fetch(event, \.fetching, updating: true, eventHandler: self.makeCancelledHandler(id))
        case .pair:
            fetch(event, \.fetching) { try await gate.request(id - 1) }
            fetch(event, \.fetching) { try await gate.request(id) }
        }
    }

    private func makeCancelledHandler(_ id: Int) -> @Sendable () async throws -> Int {
        withUnsafeCurrentTask { $0?.cancel() }
        let gate = self.gate
        return { try await gate.request(id) }
    }
}
