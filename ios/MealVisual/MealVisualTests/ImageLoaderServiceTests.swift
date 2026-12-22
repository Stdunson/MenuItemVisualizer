import Foundation
import Testing
import UIKit
@testable import MealVisual

private final class MockImageHTTPTransport: HTTPTransport, @unchecked Sendable {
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
struct ImageLoaderServiceTests {
    private let baseURL = URL(string: "https://example.up.railway.app")!
    private let samplePNGData = Data(
        base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mN88P/BfwAJhAPk1Ff7vQAAAABJRU5ErkJggg=="
    )!

    @Test func pollsPendingUntilReadyAndDownloadsImage() async {
        actor CallCounter {
            var statusCalls = 0
            func next() -> Int {
                statusCalls += 1
                return statusCalls
            }
        }
        let counter = CallCounter()
        let pngData = samplePNGData

        let transport = MockImageHTTPTransport { request in
            let path = request.url?.path ?? ""
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!

            if path == "/v1/dishes/dish-1/image" {
                #expect(request.value(forHTTPHeaderField: "X-Dev-Token") == "secret-dev-token")
                if await counter.next() == 1 {
                    return (#"{"status":"pending","url":null,"is_ai":false,"credit":null}"#.data(using: .utf8)!, response)
                }
                return (
                    #"{"status":"ready","url":"http://example.up.railway.app/placeholder.png","is_ai":true,"credit":null}"#.data(using: .utf8)!,
                    response
                )
            }

            if path == "/placeholder.png" {
                #expect(request.url?.scheme == "https")
                return (pngData, response)
            }

            Issue.record("Unexpected request path: \(path)")
            return (Data(), response)
        }

        let client = APIClient(baseURL: baseURL, devToken: "secret-dev-token", transport: transport)
        let loader = ImageLoaderService(apiClient: client, pollDelays: [.milliseconds(10), .milliseconds(10)])

        let state = await loader.loadImage(for: makeDish(id: "dish-1"))
        guard case let .loaded(image, isAI, _) = state else {
            Issue.record("Expected loaded image state, got \(state)")
            return
        }
        #expect(image.size.width > 0)
        #expect(isAI == true)

        // Second load should hit memory cache without issuing more network requests.
        let countBeforeSecondLoad = transport.recordedRequests.count
        let cachedState = await loader.loadImage(for: makeDish(id: "dish-1"))
        guard case .loaded = cachedState else {
            Issue.record("Expected cached image state, got \(cachedState)")
            return
        }
        #expect(transport.recordedRequests.count == countBeforeSecondLoad)
    }

    @Test func downloadsDirectlyWhenImageURLIsAlreadyPresent() async {
        let pngData = samplePNGData
        let transport = MockImageHTTPTransport { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            #expect(request.url?.absoluteString == "https://example.up.railway.app/direct.jpg")
            return (pngData, response)
        }

        let client = APIClient(baseURL: baseURL, devToken: "secret-dev-token", transport: transport)
        let loader = ImageLoaderService(apiClient: client, pollDelays: [.milliseconds(10)])

        let dish = makeDish(
            id: "dish-direct",
            imageURL: "https://example.up.railway.app/direct.jpg",
            imageIsAI: false,
            imageCredit: "Wikimedia Commons"
        )

        let state = await loader.loadImage(for: dish)
        guard case let .loaded(_, isAI, credit) = state else {
            Issue.record("Expected loaded image state, got \(state)")
            return
        }
        #expect(isAI == false)
        #expect(credit == "Wikimedia Commons")
        #expect(transport.recordedRequests.count == 1)
    }

    @Test func returnsFailedWhenBackendReportsFailed() async {
        let transport = MockImageHTTPTransport { request in
            let response = HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (#"{"status":"failed","url":null,"is_ai":false,"credit":null}"#.data(using: .utf8)!, response)
        }

        let client = APIClient(baseURL: baseURL, devToken: "secret-dev-token", transport: transport)
        let loader = ImageLoaderService(apiClient: client, pollDelays: [.milliseconds(10)])

        let state = await loader.loadImage(for: makeDish(id: "dish-fail"))
        #expect(state == .failed)
    }

    // MARK: - Helpers

    private func makeDish(
        id: String,
        imageURL: String? = nil,
        imageIsAI: Bool = false,
        imageCredit: String? = nil
    ) -> Dish {
        Dish(
            dishId: id,
            name: "Margherita Pizza",
            description: "Pizza",
            ingredients: ["wheat flour"],
            flags: [],
            reviewed: false,
            imageURL: imageURL,
            imageIsAI: imageIsAI,
            imageCredit: imageCredit
        )
    }
}
