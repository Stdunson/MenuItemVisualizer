import XCTest
@testable import MenuLens

final class WarningCodeTests: XCTestCase {
    // Same list as the server's Warning codes section; update both sides together
    private let canonical = [
        "milk", "egg", "peanut", "tree_nuts", "gluten", "soy", "fish",
        "crustaceans", "molluscs", "sesame", "mustard", "sulfites", "celery", "lupin",
        "pork", "beef", "meat", "alcohol", "gelatin", "honey",
    ]

    func testRawValuesMatchTheServerList() {
        XCTAssertEqual(WarningCode.allCases.map(\.rawValue), canonical)
    }

    func testThereAreTwentyCodes() {
        XCTAssertEqual(WarningCode.allCases.count, 20)
    }

    func testEncodesAsPlainString() throws {
        let data = try JSONEncoder().encode([WarningCode.treeNuts])
        XCTAssertEqual(String(data: data, encoding: .utf8), #"["tree_nuts"]"#)
    }

    func testUnknownCodeIsNilOnFlag() {
        let flag = Flag(code: "kiwi", likelihood: .possible, source: .ai)
        XCTAssertNil(flag.warningCode)
        XCTAssertEqual(Flag(code: "lupin", likelihood: .listed, source: .menu).warningCode, .lupin)
    }
}
