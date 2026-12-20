import Foundation

// MARK: - Request DTOs

struct ScanRequest: Codable, Sendable {
    let scanId: String
    let lines: [OCRLine]
    let crops: [LineCrop]
    let targetLanguage: String

    enum CodingKeys: String, CodingKey {
        case scanId = "scan_id"
        case lines
        case crops
        case targetLanguage = "target_language"
    }
}

struct OCRLine: Codable, Sendable, Identifiable {
    let id: Int
    let text: String
    let confidence: Float
    /// Normalized bounding box `[x, y, width, height]`.
    let box: [Float]
}

struct LineCrop: Codable, Sendable {
    let lineId: Int
    let jpegBase64: String

    enum CodingKeys: String, CodingKey {
        case lineId = "line_id"
        case jpegBase64 = "jpeg_base64"
    }
}

// MARK: - Response DTOs

struct ScanResponse: Codable, Sendable {
    let scanId: String
    let items: [ScanItem]
    let unreadLineIds: [Int]
    let menuTitle: String?

    enum CodingKeys: String, CodingKey {
        case scanId = "scan_id"
        case items
        case unreadLineIds = "unread_line_ids"
        case menuTitle = "menu_title"
    }
}

struct ScanItem: Codable, Sendable {
    let item: MenuItem
    let dish: Dish?
    let status: ScanItemStatus
}

enum ScanItemStatus: String, Codable, Sendable {
    case ok
    case infoUnavailable = "info_unavailable"
}

struct MenuItem: Codable, Sendable {
    let lineIds: [Int]
    let originalName: String
    let translatedName: String
    let sourceLanguage: String
    let priceText: String?
    let menuFlags: [Flag]

    enum CodingKeys: String, CodingKey {
        case lineIds = "line_ids"
        case originalName = "original_name"
        case translatedName = "translated_name"
        case sourceLanguage = "source_language"
        case priceText = "price_text"
        case menuFlags = "menu_flags"
    }
}

struct Dish: Codable, Sendable, Identifiable {
    let dishId: String
    let name: String
    let description: String
    let ingredients: [String]
    let flags: [Flag]
    let reviewed: Bool
    let imageURL: String?
    let imageIsAI: Bool
    let imageCredit: String?

    var id: String { dishId }

    enum CodingKeys: String, CodingKey {
        case dishId = "dish_id"
        case name
        case description
        case ingredients
        case flags
        case reviewed
        case imageURL = "image_url"
        case imageIsAI = "image_is_ai"
        case imageCredit = "image_credit"
    }
}

struct Flag: Codable, Sendable, Hashable {
    let code: String
    let likelihood: FlagLikelihood
    let source: FlagSource

    var warningCode: WarningCode? {
        WarningCode(rawValue: code)
    }
}

enum FlagLikelihood: String, Codable, Sendable {
    case listed
    case common
    case possible
}

enum FlagSource: String, Codable, Sendable {
    case menu
    case reviewed
    case ai
}

// MARK: - Image Polling DTOs

struct ImageResult: Codable, Sendable {
    let status: ImageStatus
    let url: String?
    let isAI: Bool
    let credit: String?

    enum CodingKeys: String, CodingKey {
        case status
        case url
        case isAI = "is_ai"
        case credit
    }
}

enum ImageStatus: String, Codable, Sendable {
    case ready
    case pending
    case failed
}
