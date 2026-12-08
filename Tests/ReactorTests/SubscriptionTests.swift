import XCTest
import Reactor

@available(iOS 18.0, macOS 15.0, *)
final class SubscriptionTests: XCTestCase {

    @MainActor func testSubscriptionDoesNotRetainModel() async {
        let pair = AsyncStream<Int>.makeStream()
        let started = expectation(description: "Subscription started")
        let terminated = expectation(description: "Sequence terminated")
        pair.continuation.onTermination = { _ in terminated.fulfill() }
        defer { pair.continuation.finish() }
        var model: SubscriptionModel? = SubscriptionModel()
        weak let weakModel = model

        model?.subscribe(to: {
            started.fulfill()
            return pair.stream
        }, map: { .received($0) })
        await fulfillment(of: [started], timeout: 2)
        withExtendedLifetime(model) {}

        model = nil

        XCTAssertNil(weakModel)
        await fulfillment(of: [terminated], timeout: 2)
    }

    @MainActor func testSequenceValuesAreMappedToMutations() async {
        let received = expectation(description: "Mutation reduced")
        let model = SubscriptionModel(onMutation: { received.fulfill() })
        let pair = AsyncStream<Int>.makeStream()

        model.subscribe(to: { pair.stream }, map: { .received($0) })
        pair.continuation.yield(12)
        pair.continuation.finish()

        await fulfillment(of: [received], timeout: 2)
        XCTAssertEqual(model.state, [12])
    }

    @MainActor func testSequenceErrorsAreMappedToMutations() async {
        let received = expectation(description: "Error mutation reduced")
        let model = SubscriptionModel(onMutation: { received.fulfill() })
        let pair = AsyncThrowingStream<Int, any Error>.makeStream()

        model.subscribe(to: { pair.stream }, map: { .received($0) }, failure: { error in
            XCTAssertEqual(error as? SubscriptionFixtureError, .failed)
            return .failed
        })
        pair.continuation.finish(throwing: SubscriptionFixtureError.failed)

        await fulfillment(of: [received], timeout: 2)
        XCTAssertEqual(model.state, [-1])
    }

    @MainActor func testCompletedSubscriptionStillPreventsStartup() async {
        let received = expectation(description: "Terminal mutation reduced")
        let model = SubscriptionModel(onMutation: { received.fulfill() })
        let pair = AsyncThrowingStream<Int, any Error>.makeStream()

        model.subscribe(to: { pair.stream }, map: { .received($0) }, failure: { _ in .failed })
        pair.continuation.finish(throwing: SubscriptionFixtureError.failed)

        await fulfillment(of: [received], timeout: 2)
        XCTAssertEqual(model.state, [-1])

        model.start()

        XCTAssertEqual(model.transformCalls, 0)
    }

}

private enum SubscriptionFixtureError: Error, Equatable { case failed }

@MainActor private final class SubscriptionModel: Reactor {
    typealias Event = Reactor::Event<Action, Mutation, Destination>
    typealias Action = Never
    enum Mutation: Sendable { case received(Int), failed }
    typealias Destination = Never
    var destination: Never?
    private(set) var transformCalls = 0
    private let onMutation: () -> Void

    init(onMutation: @escaping () -> Void = {}) {
        self.onMutation = onMutation
    }

    static func makeLogger() -> (any ReactorLogger)? { nil }
    func makeInitialState() -> [Int] { [] }
    func transform() { transformCalls += 1 }

    func reduce(state: inout [Int], event: Event) {
        switch event.kind {
        case .mutation(.received(let value)): state.append(value)
        case .mutation(.failed): state.append(-1)
        default: break
        }
        onMutation()
    }
}
