import XCTest
@testable import Reactor

final class EventTests: XCTestCase {

    func testMutationConversionPreservesIdentityAndPayload() {
        let event = Reactor::Event<Never, AnyMutation, Never>(
            kind: .mutation(AnyMutation(3)),
            codeLocation: CodeLocationIdentifier()
        )

        let converted = event.castMutation { $0.as(Int.self) ?? -1 }

        XCTAssertTrue(event.id === converted.id)
        guard case .mutation(let value) = converted.kind else {
            return XCTFail("Expected a mutation")
        }
        XCTAssertEqual(value, 3)
    }

}
