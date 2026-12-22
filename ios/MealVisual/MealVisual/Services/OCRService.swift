import Foundation
import UIKit
import Vision

/// Result of on-device OCR extraction, ready to be sent in `ScanRequest`.
struct OCRScanResult: Sendable {
    let lines: [OCRLine]
    let crops: [LineCrop]
}

enum OCRServiceError: LocalizedError, Sendable {
    case invalidImage
    case noTextDetected
    case recognitionFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "The selected image could not be processed."
        case .noTextDetected:
            return "No readable menu text was found in this image."
        case .recognitionFailed(let reason):
            return "Text recognition failed: \(reason)"
        }
    }
}

/// On-device menu OCR powered by Apple Vision (`VNRecognizeTextRequest`).
/// Extracts normalized text lines, confidence scores, top-left normalized bounding boxes,
/// and JPEG crops for low-confidence lines.
struct OCRService: Sendable {
    static let shared = OCRService()

    /// Lines with confidence below this threshold are cropped and sent as `LineCrop`s.
    nonisolated static let lowConfidenceThreshold: Float = 0.75
    nonisolated static let maxLines = 300
    nonisolated static let maxCrops = 20
    nonisolated static let maxCropJPEGBytes = 500_000
    nonisolated static let maxCropBase64Length = 700_000
    nonisolated static let maxLineTextLength = 500

    init() {}

    /// Runs `VNRecognizeTextRequest` on the given `UIImage` off the main actor.
    nonisolated func recognizeText(
        from image: UIImage,
        recognitionLanguages: [String] = []
    ) async throws -> OCRScanResult {
        guard let uprightCGImage = normalizedUpCGImage(from: image) else {
            throw OCRServiceError.invalidImage
        }

        return try await Task.detached(priority: .userInitiated) {
            try Self.performRecognition(
                on: uprightCGImage,
                recognitionLanguages: recognitionLanguages
            )
        }.value
    }

    /// Runs `VNRecognizeTextRequest` on raw image data (e.g., from `PhotosPickerItem`).
    nonisolated func recognizeText(
        from imageData: Data,
        recognitionLanguages: [String] = []
    ) async throws -> OCRScanResult {
        guard let image = UIImage(data: imageData) else {
            throw OCRServiceError.invalidImage
        }
        return try await recognizeText(from: image, recognitionLanguages: recognitionLanguages)
    }

    // MARK: - Vision Pipeline

    private nonisolated static func performRecognition(
        on cgImage: CGImage,
        recognitionLanguages: [String]
    ) throws -> OCRScanResult {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        if recognitionLanguages.isEmpty {
            request.automaticallyDetectsLanguage = true
        } else {
            request.automaticallyDetectsLanguage = false
            request.recognitionLanguages = recognitionLanguages
        }

        let handler = VNImageRequestHandler(cgImage: cgImage, options: [:])
        do {
            try handler.perform([request])
        } catch {
            throw OCRServiceError.recognitionFailed(error.localizedDescription)
        }

        let observations = request.results ?? []
        guard !observations.isEmpty else {
            throw OCRServiceError.noTextDetected
        }

        struct ExtractedLine {
            let text: String
            let confidence: Float
            let box: [Float]
            let visionBox: CGRect
        }

        var extracted: [ExtractedLine] = []
        extracted.reserveCapacity(observations.count)

        for observation in observations {
            guard let candidate = observation.topCandidates(1).first else { continue }

            let trimmed = candidate.string.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }

            let clampedText = String(trimmed.prefix(maxLineTextLength))
            let confidence = min(max(candidate.confidence, 0.0), 1.0)
            let normalizedBox = convertVisionBoxToTopLeft(observation.boundingBox)

            extracted.append(
                ExtractedLine(
                    text: clampedText,
                    confidence: confidence,
                    box: normalizedBox,
                    visionBox: observation.boundingBox
                )
            )
        }

        guard !extracted.isEmpty else {
            throw OCRServiceError.noTextDetected
        }

        // Sort top-to-bottom (y), then left-to-right (x) before assigning sequential IDs.
        extracted.sort {
            if $0.box[1] != $1.box[1] {
                return $0.box[1] < $1.box[1]
            }
            return $0.box[0] < $1.box[0]
        }

        var lines: [OCRLine] = []
        var visionBoxesByLineId: [Int: CGRect] = [:]
        lines.reserveCapacity(min(extracted.count, maxLines))

        for (index, item) in extracted.prefix(maxLines).enumerated() {
            let lineId = index + 1
            lines.append(
                OCRLine(
                    id: lineId,
                    text: item.text,
                    confidence: item.confidence,
                    box: item.box
                )
            )
            visionBoxesByLineId[lineId] = item.visionBox
        }

        let crops = buildLowConfidenceCrops(
            from: cgImage,
            lines: lines,
            visionBoxesByLineId: visionBoxesByLineId
        )

        return OCRScanResult(lines: lines, crops: crops)
    }

    /// Converts Vision's bottom-left normalized `CGRect` into top-left `[x, y, width, height]`.
    nonisolated static func convertVisionBoxToTopLeft(_ visionBox: CGRect) -> [Float] {
        let x = clamp01(Float(visionBox.origin.x))
        let y = clamp01(Float(1.0 - visionBox.origin.y - visionBox.size.height))
        let width = min(clamp01(Float(visionBox.size.width)), 1.0 - x)
        let height = min(clamp01(Float(visionBox.size.height)), 1.0 - y)
        return [x, y, width, height]
    }

    // MARK: - Low-Confidence Cropping

    private nonisolated static func buildLowConfidenceCrops(
        from cgImage: CGImage,
        lines: [OCRLine],
        visionBoxesByLineId: [Int: CGRect]
    ) -> [LineCrop] {
        let lowConfidenceLines = lines
            .filter { $0.confidence < lowConfidenceThreshold }
            .sorted { $0.confidence < $1.confidence }
            .prefix(maxCrops)

        var crops: [LineCrop] = []
        crops.reserveCapacity(lowConfidenceLines.count)

        for line in lowConfidenceLines {
            guard let visionBox = visionBoxesByLineId[line.id],
                  let jpegBase64 = cropAndEncodeJPEG(cgImage: cgImage, visionBox: visionBox) else {
                continue
            }
            crops.append(LineCrop(lineId: line.id, jpegBase64: jpegBase64))
        }

        return crops
    }

    private nonisolated static func cropAndEncodeJPEG(
        cgImage: CGImage,
        visionBox: CGRect
    ) -> String? {
        let imageWidth = CGFloat(cgImage.width)
        let imageHeight = CGFloat(cgImage.height)
        guard imageWidth > 0, imageHeight > 0 else { return nil }

        // Add slight padding around the text line so edge characters are preserved.
        let padX = visionBox.width * 0.04
        let padY = visionBox.height * 0.12

        let paddedVisionRect = CGRect(
            x: max(0, visionBox.minX - padX),
            y: max(0, visionBox.minY - padY),
            width: min(1 - max(0, visionBox.minX - padX), visionBox.width + padX * 2),
            height: min(1 - max(0, visionBox.minY - padY), visionBox.height + padY * 2)
        )

        let pixelRect = CGRect(
            x: floor(paddedVisionRect.minX * imageWidth),
            y: floor((1.0 - paddedVisionRect.maxY) * imageHeight),
            width: ceil(paddedVisionRect.width * imageWidth),
            height: ceil(paddedVisionRect.height * imageHeight)
        ).intersection(CGRect(x: 0, y: 0, width: imageWidth, height: imageHeight))

        guard !pixelRect.isNull, pixelRect.width >= 1, pixelRect.height >= 1,
              let croppedCG = cgImage.cropping(to: pixelRect) else {
            return nil
        }

        let croppedUIImage = UIImage(cgImage: croppedCG)
        let qualities: [CGFloat] = [0.8, 0.6, 0.4, 0.25]

        for quality in qualities {
            guard let data = croppedUIImage.jpegData(compressionQuality: quality) else { continue }
            if data.count <= maxCropJPEGBytes {
                let base64 = data.base64EncodedString()
                if base64.count <= maxCropBase64Length {
                    return base64
                }
            }
        }

        return nil
    }

    // MARK: - Orientation Normalization

    /// Renders any rotated `UIImage` into an upright `.up` `CGImage` so Vision boxes
    /// and pixel crops share the exact same coordinate space.
    private nonisolated func normalizedUpCGImage(from image: UIImage) -> CGImage? {
        if image.imageOrientation == .up, let cgImage = image.cgImage {
            return cgImage
        }

        let size = image.size
        guard size.width > 0, size.height > 0 else { return nil }

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
        return rendered.cgImage
    }

    private nonisolated static func clamp01(_ value: Float) -> Float {
        min(max(value, 0.0), 1.0)
    }
}
