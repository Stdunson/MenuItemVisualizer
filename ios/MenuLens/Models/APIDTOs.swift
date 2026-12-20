import Foundation

// Codable types matching the server contract in docs/server-and-database-design.md.
// Keys are listed explicitly so decoding does not depend on a decoder key strategy.

// MARK: - Request

struct ScanRequest: Codable, Equatable, Sendable {
    var scanId: String  // fresh UUID per scan; reuse it when retrying
    var lines: [OCRLine]
    var crops: [LineCrop]
    var targetLanguage: String  // lowercase code: en, es, fr, de, ja

    enum CodingKeys: String, CodingKey {
        case scanId = "scan_id"
        case lines, crops
        case targetLanguage = "target_language"
    }
}

struct OCRLine: Codable, Equatable, Sendable {
    var id: Int
    var text: String
    var confidence: Float  // 0...1
    var box: [Float]  // [x, y, width, height], normalized
}

struct LineCrop: Codable, Equatable, Sendable {
    var lineId: Int
    var jpegBase64: String  // only for low-confidence lines, max 20 crops, 500 KB each

    enum CodingKeys: String, CodingKey {
        case lineId = "line_id"
        case jpegBase64 = "jpeg_base64"
    }
}

// MARK: - Response

struct ScanResponse: Codable, Equatable, Sendable {
    var scanId: String
    var items: [ScanItem]
    var unreadLineIds: [Int]
    var menuTitle: String?

    enum CodingKeys: String, CodingKey {
        case scanId = "scan_id"
        case items
        case unreadLineIds = "unread_line_ids"
        case menuTitle = "menu_title"
    }
}

struct ScanItem: Codable, Equatable, Sendable {
    var item: MenuItem
    var dish: Dish?
    var status: String  // "ok" or "info_unavailable"
}

struct MenuItem: Codable, Equatable, Sendable {
    var lineIds: [Int]
    var originalName: String
    var translatedName: String
    var sourceLanguage: String
    var priceText: String?
    var menuFlags: [Flag]

    enum CodingKeys: String, CodingKey {
        case lineIds = "line_ids"
        case originalName = "original_name"
        case translatedName = "translated_name"
        case sourceLanguage = "source_language"
        case priceText = "price_text"
        case menuFlags = "menu_flags"
    }
}

struct Dish: Codable, Equatable, Sendable {
    var dishId: String
    var name: String
    var description: String
    var ingredients: [String]
    var flags: [Flag]
    var reviewed: Bool
    var imageUrl: String?
    var imageIsAi: Bool
    var imageCredit: String?  // author and license text for Commons photos

    enum CodingKeys: String, CodingKey {
        case dishId = "dish_id"
        case name, description, ingredients, flags, reviewed
        case imageUrl = "image_url"
        case imageIsAi = "image_is_ai"
        case imageCredit = "image_credit"
    }
}

struct Flag: Codable, Equatable, Sendable {
    var code: String  // kept as a String so a code added later never breaks decoding
    var likelihood: FlagLikelihood
    var source: FlagSource

    /// nil when the server sends a code this app version does not know yet
    var warningCode: WarningCode? { WarningCode(rawValue: code) }
}

enum FlagLikelihood: String, Codable, Sendable {
    case listed, common, possible
}

enum FlagSource: String, Codable, Sendable {
    case menu, reviewed, ai
}

struct ImageResult: Codable, Equatable, Sendable {
    var status: ImageStatus
    var url: String?
    var isAi: Bool
    var credit: String?

    enum CodingKeys: String, CodingKey {
        case status, url
        case isAi = "is_ai"
        case credit
    }
}

enum ImageStatus: String, Codable, Sendable {
    case ready, pending, failed
}
