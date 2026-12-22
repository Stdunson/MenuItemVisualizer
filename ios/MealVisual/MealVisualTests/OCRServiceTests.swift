import Testing
import UIKit
@testable import MealVisual

@MainActor
struct OCRServiceTests {
    @Test func visionBoxConvertsToTopLeftCoordinates() {
        let visionBox = CGRect(x: 0.1, y: 0.2, width: 0.5, height: 0.15)
        let box = OCRService.convertVisionBoxToTopLeft(visionBox)

        #expect(box.count == 4)
        #expect(abs(box[0] - 0.1) < 0.0001)
        #expect(abs(box[1] - 0.65) < 0.0001)
        #expect(abs(box[2] - 0.5) < 0.0001)
        #expect(abs(box[3] - 0.15) < 0.0001)
    }

    @Test func visionBoxClampsOutOfBoundsValues() {
        let outOfBounds = CGRect(x: -0.2, y: -0.1, width: 1.5, height: 1.4)
        let box = OCRService.convertVisionBoxToTopLeft(outOfBounds)

        #expect(box.count == 4)
        #expect(box[0] >= 0 && box[0] <= 1)
        #expect(box[1] >= 0 && box[1] <= 1)
        #expect(box[2] >= 0 && box[0] + box[2] <= 1.0001)
        #expect(box[3] >= 0 && box[1] + box[3] <= 1.0001)
    }

    @Test func recognizeTextExtractsLinesFromSyntheticMenuImage() async throws {
        let image = renderMenuImage(lines: [
            "Grilled Salmon  $24",
            "Truffle Risotto  $22",
            "Contains: Fish, Milk"
        ])

        let result = try await OCRService.shared.recognizeText(from: image)

        #expect(!result.lines.isEmpty)

        let combinedText = result.lines.map(\.text).joined(separator: " ").lowercased()
        #expect(combinedText.contains("salmon"))
        #expect(combinedText.contains("risotto"))

        for (index, line) in result.lines.enumerated() {
            #expect(line.id == index + 1)
            #expect(line.confidence >= 0 && line.confidence <= 1)
            #expect(line.box.count == 4)
            #expect(line.box.allSatisfy { $0 >= 0 && $0 <= 1 })
            if index > 0 {
                let prev = result.lines[index - 1].box
                #expect(prev[1] <= line.box[1])
                if prev[1] == line.box[1] {
                    #expect(prev[0] <= line.box[0])
                }
            }
        }

        #expect(result.crops.count <= OCRService.maxCrops)
    }

    @Test func recognizeTextThrowsOnBlankImage() async {
        let blankImage = renderMenuImage(lines: [])

        await #expect(throws: OCRServiceError.self) {
            _ = try await OCRService.shared.recognizeText(from: blankImage)
        }
    }

    @Test func recognizeTextThrowsOnInvalidImageData() async {
        let invalidData = Data("not-an-image".utf8)

        await #expect(throws: OCRServiceError.self) {
            _ = try await OCRService.shared.recognizeText(from: invalidData)
        }
    }

    // MARK: - Helpers

    private func renderMenuImage(lines: [String]) -> UIImage {
        let size = CGSize(width: 900, height: 500)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        return renderer.image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))

            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 42, weight: .semibold),
                .foregroundColor: UIColor.black
            ]

            for (index, line) in lines.enumerated() {
                let point = CGPoint(x: 60, y: 70 + index * 90)
                NSString(string: line).draw(at: point, withAttributes: attributes)
            }
        }
    }
}
