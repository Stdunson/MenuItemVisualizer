import Foundation
import Testing
import UIKit
@testable import MealVisual

private final class MockHTTPTransport: HTTPTransport, @unchecked Sendable {
    private let lock = NSLock()
    nonisolated(unsafe) private var _recordedRequests: [URLRequest] = []
    private let handler: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    var recordedRequests: [URLRequest] {
        lock.withLock { _recordedRequests }
    }

    init(handler: @escaping @Sendable (URLRequest) async throws -> (Data, URLResponse)) {
        self.handler = handler
    }

    nonisolated func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock { _recordedRequests.append(request) }
        return try await handler(request)
    }
}

@MainActor
struct APIClientTests {
    private let baseURL = URL(string: "https://example.up.railway.app")!

    @Test func submitScanSendsDevTokenAndClientScanId() async throws {
        let responseJSON = """
        {
          "scan_id": "scan-123",
          "items": [
            {
              "item": {
                "line_ids": [1],
                "original_name": "Pad Thai",
                "translated_name": "Pad Thai",
                "source_language": "en",
                "price_text": "$12.50",
                "menu_flags": []
              },
              "dish": {
                "dish_id": "dish-pad-thai",
                "name": "Pad Thai",
                "description": "[sample] Stir-fried rice noodles",
                "ingredients": ["rice noodles", "egg", "peanut"],
                "flags": [
                  { "code": "peanut", "likelihood": "common", "source": "ai" }
                ],
                "reviewed": false,
                "image_url": null,
                "image_is_ai": false
              },
              "status": "ok"
            }
          ],
          "unread_line_ids": []
        }
        """.data(using: .utf8)!

        let transport = MockHTTPTransport { request in
            let response = HTTPURLResponse(
                url: request.url!,
                statusCode: 200,
                httpVersion: nil,
                headerFields: nil
            )!
            return (responseJSON, response)
        }

        let client = APIClient(baseURL: baseURL, devToken: "secret-dev-token", transport: transport)
        let lines = [OCRLine(id: 1, text: "Pad Thai $12.50", confidence: 0.95, box: [0.1, 0.2, 0.5, 0.05])]

        let result = try await client.submitScan(scanId: "scan-123", lines: lines, targetLanguage: "en")

        #expect(result.scanId == "scan-123")
        #expect(result.items.count == 1)
        #expect(result.items[0].dish?.dishId == "dish-pad-thai")

        let sent = try #require(transport.recordedRequests.first)
        #expect(sent.httpMethod == "POST")
        #expect(sent.url?.path == "/v1/scans")
        #expect(sent.timeoutInterval == 60)
        #expect(sent.value(forHTTPHeaderField: "X-Dev-Token") == "secret-dev-token")

        let body = try #require(sent.httpBody)
        let decodedRequest = try JSONDecoder().decode(ScanRequest.self, from: body)
        #expect(decodedRequest.scanId == "scan-123")
        #expect(decodedRequest.lines.count == 1)
    }

    @Test func submitScanThrowsUnauthorizedOn401() async {
        let transport = MockHTTPTransport { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 401, httpVersion: nil, headerFields: nil)!
            return (#"{"detail":"not authorized"}"#.data(using: .utf8)!, response)
        }

        let client = APIClient(baseURL: baseURL, devToken: "wrong", transport: transport)
        let lines = [OCRLine(id: 1, text: "Pad Thai", confidence: 0.9, box: [0, 0, 1, 1])]

        await #expect(throws: APIClientError.unauthorized) {
            _ = try await client.submitScan(scanId: "scan-401", lines: lines)
        }
    }
}
