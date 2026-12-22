import Foundation

protocol HTTPTransport: Sendable {
    nonisolated func data(for request: URLRequest) async throws -> (Data, URLResponse)
}

extension URLSession: HTTPTransport {}

enum APIClientError: LocalizedError, Equatable, Sendable {
    case invalidURL
    case unauthorized
    case rateLimited
    case httpError(statusCode: Int, message: String?)
    case decodingError(String)
    case networkError(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "The backend URL is invalid."
        case .unauthorized:
            return "Unauthorized (401). Check your X-Dev-Token in APIConfig or Xcode environment variables."
        case .rateLimited:
            return "Rate limit reached (429). Please wait a moment before scanning again."
        case .httpError(let statusCode, let message):
            if let message, !message.isEmpty {
                return "Server error (\(statusCode)): \(message)"
            }
            return "Server returned status \(statusCode)."
        case .decodingError(let reason):
            return "Could not read server response: \(reason)"
        case .networkError(let reason):
            return "Network error: \(reason)"
        }
    }
}

/// Async `URLSession` client for the MenuLens FastAPI backend.
final class APIClient: Sendable {
    nonisolated static let shared = APIClient()

    private let baseURL: URL
    private let devToken: String?
    private let transport: any HTTPTransport

    nonisolated init(
        baseURL: URL = APIConfig.baseURL,
        devToken: String? = APIConfig.devToken,
        transport: any HTTPTransport = URLSession.shared
    ) {
        self.baseURL = baseURL
        self.devToken = devToken
        self.transport = transport
    }

    // MARK: - Endpoints

    nonisolated func submitScan(
        scanId: String,
        lines: [OCRLine],
        crops: [LineCrop] = [],
        targetLanguage: String = "en"
    ) async throws -> ScanResponse {
        let url = baseURL.appending(path: "v1/scans")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        applyAuthHeader(to: &request)

        let payload = ScanRequest(
            scanId: scanId,
            lines: lines,
            crops: crops,
            targetLanguage: targetLanguage.lowercased()
        )

        let encoder = JSONEncoder()
        request.httpBody = try encoder.encode(payload)

        return try await performJSON(request, as: ScanResponse.self)
    }

    nonisolated func fetchDishImage(dishId: String) async throws -> ImageResult {
        let encodedDishId = dishId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? dishId
        let url = baseURL.appending(path: "v1/dishes/\(encodedDishId)/image")
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        applyAuthHeader(to: &request)

        return try await performJSON(request, as: ImageResult.self)
    }

    nonisolated func downloadImageData(from url: URL) async throws -> Data {
        let normalizedURL = normalizeImageURL(url)
        var request = URLRequest(url: normalizedURL)
        request.httpMethod = "GET"
        request.timeoutInterval = 20

        let (data, response) = try await performRaw(request)
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.networkError("Invalid response.")
        }
        guard (200...299).contains(http.statusCode) else {
            throw mapHTTPError(statusCode: http.statusCode, data: data)
        }
        return data
    }

    // MARK: - Helpers

    nonisolated func normalizeImageURL(_ url: URL) -> URL {
        // Railway reverse proxies can cause FastAPI `request.url_for(...)` to emit `http://`
        // for the same host; upgrade to `https://` when `baseURL` is HTTPS so iOS ATS allows it.
        guard baseURL.scheme?.lowercased() == "https",
              url.scheme?.lowercased() == "http",
              url.host?.lowercased() == baseURL.host?.lowercased(),
              var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url
        }
        components.scheme = "https"
        return components.url ?? url
    }

    private nonisolated func applyAuthHeader(to request: inout URLRequest) {
        if let devToken, !devToken.isEmpty {
            request.setValue(devToken, forHTTPHeaderField: "X-Dev-Token")
        }
    }

    private nonisolated func performJSON<T: Decodable>(_ request: URLRequest, as type: T.Type) async throws -> T {
        let (data, response) = try await performRaw(request)
        guard let http = response as? HTTPURLResponse else {
            throw APIClientError.networkError("Invalid server response.")
        }

        guard (200...299).contains(http.statusCode) else {
            throw mapHTTPError(statusCode: http.statusCode, data: data)
        }

        do {
            let decoder = JSONDecoder()
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIClientError.decodingError(error.localizedDescription)
        }
    }

    private nonisolated func performRaw(_ request: URLRequest) async throws -> (Data, URLResponse) {
        do {
            return try await transport.data(for: request)
        } catch let error as APIClientError {
            throw error
        } catch {
            throw APIClientError.networkError(error.localizedDescription)
        }
    }

    private nonisolated func mapHTTPError(statusCode: Int, data: Data) -> APIClientError {
        switch statusCode {
        case 401:
            return .unauthorized
        case 429:
            return .rateLimited
        default:
            let detail = extractErrorDetail(from: data)
            return .httpError(statusCode: statusCode, message: detail)
        }
    }

    private nonisolated func extractErrorDetail(from data: Data) -> String? {
        guard !data.isEmpty,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let detail = json["detail"] as? String else {
            return nil
        }
        return detail
    }
}
