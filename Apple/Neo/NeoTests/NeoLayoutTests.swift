import XCTest
@testable import Neo

final class NeoLayoutTests: XCTestCase {
    func testCompactWidthUsesTheFullProposedWidth() {
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 320, isRegularWidth: false), 320)
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 390, isRegularWidth: false), 390)
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 430, isRegularWidth: false), 430)
    }

    func testRegularWidthCapsTheReadingColumn() {
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 744, isRegularWidth: true), NeoLayout.readableMaxWidth)
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 834, isRegularWidth: true), NeoLayout.readableMaxWidth)
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 1024, isRegularWidth: true), NeoLayout.readableMaxWidth)
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 1366, isRegularWidth: true), NeoLayout.readableMaxWidth)
    }

    func testANarrowRegularWindowIsNotWiderThanTheWindow() {
        XCTAssertEqual(NeoLayout.contentWidth(proposed: 520, isRegularWidth: true), 520)
    }
}
