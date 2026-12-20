import XCTest
@testable import MenuLens

final class APIDTOsTests: XCTestCase {
    // Real output of POST /v1/scans from the starter server
    private let scanResponseJSON = #"""
    {
      "scan_id": "fixture-1",
      "items": [
        {
          "item": {
            "line_ids": [0],
            "original_name": "Pad Thai",
            "translated_name": "Pad Thai",
            "source_language": "en",
            "price_text": "$12.50",
            "menu_flags": []
          },
          "dish": {
            "dish_id": "32f0eb821e8f5e208563b4e8100d27c1",
            "name": "Pad Thai",
            "description": "[sample] Stir-fried rice noodles",
            "ingredients": ["rice noodles", "egg", "peanut", "fish sauce"],
            "flags": [
              { "code": "peanut", "likelihood": "common", "source": "ai" },
              { "code": "egg", "likelihood": "common", "source": "ai" }
            ],
            "reviewed": false,
            "image_url": null,
            "image_is_ai": false,
            "image_credit": null
          },
          "status": "ok"
        },
        {
          "item": {
            "line_ids": [1],
            "original_name": "Unknown Special 9",
            "translated_name": "Unknown Special 9",
            "source_language": "en",
            "price_text": null,
            "menu_flags": []
          },
          "dish": null,
          "status": "info_unavailable"
        }
      ],
      "unread_line_ids": [],
      "menu_title": "Sample Bistro"
    }
    """#

    func testDecodesScanResponse() throws {
        let response = try JSONDecoder().decode(ScanResponse.self, from: Data(scanResponseJSON.utf8))

        XCTAssertEqual(response.scanId, "fixture-1")
        XCTAssertEqual(response.menuTitle, "Sample Bistro")
        XCTAssertEqual(response.unreadLineIds, [])
        XCTAssertEqual(response.items.count, 2)

        let first = response.items[0]
        XCTAssertEqual(first.status, "ok")
        XCTAssertEqual(first.item.priceText, "$12.50")
        XCTAssertEqual(first.dish?.dishId, "32f0eb821e8f5e208563b4e8100d27c1")
        XCTAssertEqual(first.dish?.flags.compactMap(\.warningCode), [.peanut, .egg])
        XCTAssertNil(first.dish?.imageUrl)
        XCTAssertEqual(first.dish?.imageIsAi, false)

        let second = response.items[1]
        XCTAssertEqual(second.status, "info_unavailable")
        XCTAssertNil(second.dish)
        XCTAssertNil(second.item.priceText)
    }

    func testOptionalFieldsMayBeMissing() throws {
        // An older server build sends no menu_title and no image_credit
        let json = #"""
        {
          "scan_id": "s1",
          "items": [{
            "item": { "line_ids": [0], "original_name": "A", "translated_name": "A",
                      "source_language": "en", "menu_flags": [] },
            "dish": { "dish_id": "d1", "name": "A", "description": "", "ingredients": [],
                      "flags": [], "reviewed": false, "image_is_ai": false },
            "status": "ok"
          }],
          "unread_line_ids": [3]
        }
        """#
        let response = try JSONDecoder().decode(ScanResponse.self, from: Data(json.utf8))
        XCTAssertNil(response.menuTitle)
        XCTAssertNil(response.items[0].dish?.imageCredit)
        XCTAssertEqual(response.unreadLineIds, [3])
    }

    func testDecodesImageResults() throws {
        let pending = try JSONDecoder().decode(
            ImageResult.self,
            from: Data(#"{"status":"pending","url":null,"is_ai":false,"credit":null}"#.utf8))
        XCTAssertEqual(pending.status, .pending)
        XCTAssertNil(pending.url)

        let ready = try JSONDecoder().decode(
            ImageResult.self,
            from: Data(#"{"status":"ready","url":"https://x/y.jpg","is_ai":false,"credit":"Jane, CC BY-SA 4.0"}"#.utf8))
        XCTAssertEqual(ready.status, .ready)
        XCTAssertEqual(ready.credit, "Jane, CC BY-SA 4.0")
    }

    func testEncodesScanRequestWithSnakeCaseKeys() throws {
        let request = ScanRequest(
            scanId: "abc",
            lines: [OCRLine(id: 0, text: "Pad Thai", confidence: 0.5, box: [0.1, 0.2, 0.5, 0.25])],
            crops: [LineCrop(lineId: 0, jpegBase64: "AAAA")],
            targetLanguage: "en")

        let data = try JSONEncoder().encode(request)
        let object = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])

        XCTAssertEqual(object["scan_id"] as? String, "abc")
        XCTAssertEqual(object["target_language"] as? String, "en")
        let crop = try XCTUnwrap((object["crops"] as? [[String: Any]])?.first)
        XCTAssertEqual(crop["line_id"] as? Int, 0)
        XCTAssertEqual(crop["jpeg_base64"] as? String, "AAAA")
        let line = try XCTUnwrap((object["lines"] as? [[String: Any]])?.first)
        XCTAssertEqual((line["box"] as? [Double])?.count, 4)
    }
}
