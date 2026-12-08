import XCTest
import Reactor

final class EventSourceTests: XCTestCase {

    func testNamedParametersKeepTheirOriginalTypes() {
        let value = SourceFixture.load(id: 42, force: true)
        XCTAssertEqual(value.caseName, "load")
        XCTAssertEqual(value.caseParameters["id"] as? Int, 42)
        XCTAssertEqual(value.caseParameters["force"] as? Bool, true)
        XCTAssertTrue(SourceFixture.refresh.caseParameters.isEmpty)
    }

    func testOptionalNilRemainsAParameter() {
        let parameters = SourceFixture.optional(nil).caseParameters
        XCTAssertEqual(parameters.count, 1)
        guard let value = parameters["0"] else { return XCTFail("Missing nil parameter") }
        switch value as? Int? {
        case .some(.none): break
        default: XCTFail("Optional nil was not preserved")
        }
    }

    func testTupleIsOneParameterAndUnnamedValuesArePositional() {
        let tuple = SourceFixture.point((x: 2, y: 3)).caseParameters
        XCTAssertEqual(tuple.count, 1)
        XCTAssertEqual((tuple["0"] as? (x: Int, y: Int))?.x, 2)
        XCTAssertEqual((tuple["0"] as? (x: Int, y: Int))?.y, 3)
        let values = SourceFixture.combine(7, "hello").caseParameters
        XCTAssertEqual(values["0"] as? Int, 7)
        XCTAssertEqual(values["1"] as? String, "hello")
    }

    func testPayloadIsNotFormatted() {
        XCTAssertTrue(SourceFixture.payload(OpaquePayload()).caseParameters["0"] is OpaquePayload)
    }

}

@EventSource private enum SourceFixture {
    case refresh
    case load(id: Int, force: Bool)
    case optional(Int?)
    case point((x: Int, y: Int))
    case combine(Int, String)
    case payload(OpaquePayload)
}

private struct OpaquePayload: Sendable, CustomStringConvertible {
    var description: String { "formatted payload" }
}

