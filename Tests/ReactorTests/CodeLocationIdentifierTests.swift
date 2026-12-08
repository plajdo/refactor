import XCTest
import Reactor

final class CodeLocationIdentifierTests: XCTestCase {

    func testEqualityAndHashingIgnoreFunctionName() {
        let location = CodeLocationIdentifier("Fixture.swift", 17, 9, functionName: "load()")
        let samePlace = CodeLocationIdentifier("Fixture.swift", 17, 9, functionName: "other()")
        let differentPlace = CodeLocationIdentifier("Fixture.swift", 18, 9, functionName: "load()")

        XCTAssertEqual(location, samePlace)
        XCTAssertNotEqual(location, differentPlace)
        XCTAssertEqual(Set([location, samePlace, differentPlace]).count, 2)
    }

}
