import Foundation
import Observation

@Observable
final class ScanViewModel {
    enum State {
        case idle
        case loading(scanId: String)
        case results(ScanResponse)
        case error(message: String, scanId: String, ocrResult: OCRScanResult)
    }

    var state: State = .idle

    private let apiClient: APIClient
    private var activeTask: Task<Void, Never>?

    init(apiClient: APIClient = .shared) {
        self.apiClient = apiClient
    }

    func submitOCRResult(_ ocrResult: OCRScanResult, targetLanguage: String = "en") {
        let scanId = UUID().uuidString
        runScan(scanId: scanId, ocrResult: ocrResult, targetLanguage: targetLanguage)
    }

    func retryLastScan(targetLanguage: String = "en") {
        guard case let .error(_, scanId, ocrResult) = state else { return }
        runScan(scanId: scanId, ocrResult: ocrResult, targetLanguage: targetLanguage)
    }

    func cancelScan() {
        activeTask?.cancel()
        activeTask = nil
        state = .idle
    }

    func resetToScanner() {
        activeTask?.cancel()
        activeTask = nil
        state = .idle
    }

    private func runScan(scanId: String, ocrResult: OCRScanResult, targetLanguage: String) {
        activeTask?.cancel()
        state = .loading(scanId: scanId)

        activeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let response = try await apiClient.submitScan(
                    scanId: scanId,
                    lines: ocrResult.lines,
                    crops: ocrResult.crops,
                    targetLanguage: targetLanguage
                )
                guard !Task.isCancelled else { return }
                state = .results(response)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                state = .error(
                    message: error.localizedDescription,
                    scanId: scanId,
                    ocrResult: ocrResult
                )
            }
        }
    }
}
