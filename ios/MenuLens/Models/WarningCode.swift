import Foundation

/// The 20 canonical warning codes, shared with the server.
/// Raw values must match the server exactly. Codes are never renamed once shipped, only added.
enum WarningCode: String, Codable, CaseIterable, Identifiable, Sendable {
    // 14 EU allergens
    case milk, egg, peanut, treeNuts = "tree_nuts", gluten, soy, fish
    case crustaceans, molluscs, sesame, mustard, sulfites, celery, lupin

    // 6 dietary and religious blocks
    case pork, beef, meat, alcohol, gelatin, honey

    var id: String { rawValue }
}
