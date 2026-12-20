import Foundation

/// Canonical 20 warning codes shared between the iOS client and backend server.
/// Raw values are immutable once shipped.
enum WarningCode: String, Codable, CaseIterable, Identifiable, Sendable {
    // MARK: - 14 EU Allergens
    case milk
    case egg
    case peanut
    case treeNuts = "tree_nuts"
    case gluten
    case soy
    case fish
    case crustaceans
    case molluscs
    case sesame
    case mustard
    case sulfites
    case celery
    case lupin

    // MARK: - 6 Dietary & Religious Blocks
    case pork
    case beef
    case meat
    case alcohol
    case gelatin
    case honey

    var id: String { rawValue }

    /// Combined codes toggled by the UI "Shellfish" chip.
    static let shellfishCodes: Set<WarningCode> = [.crustaceans, .molluscs]

    var isEUAllergen: Bool {
        switch self {
        case .milk, .egg, .peanut, .treeNuts, .gluten, .soy, .fish,
             .crustaceans, .molluscs, .sesame, .mustard, .sulfites, .celery, .lupin:
            return true
        case .pork, .beef, .meat, .alcohol, .gelatin, .honey:
            return false
        }
    }

    var displayName: String {
        switch self {
        case .milk: return "Milk"
        case .egg: return "Egg"
        case .peanut: return "Peanut"
        case .treeNuts: return "Tree Nuts"
        case .gluten: return "Gluten"
        case .soy: return "Soy"
        case .fish: return "Fish"
        case .crustaceans: return "Crustaceans"
        case .molluscs: return "Molluscs"
        case .sesame: return "Sesame"
        case .mustard: return "Mustard"
        case .sulfites: return "Sulfites"
        case .celery: return "Celery"
        case .lupin: return "Lupin"
        case .pork: return "Pork"
        case .beef: return "Beef"
        case .meat: return "Meat"
        case .alcohol: return "Alcohol"
        case .gelatin: return "Gelatin"
        case .honey: return "Honey"
        }
    }
}

/// Client-only dietary preset shortcuts that toggle sets of `WarningCode` values.
enum DietPreset: String, CaseIterable, Identifiable, Sendable {
    case vegetarian
    case vegan
    case glutenFree = "gluten_free"

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .vegetarian: return "Vegetarian"
        case .vegan: return "Vegan"
        case .glutenFree: return "Gluten Free"
        }
    }

    var warningCodes: Set<WarningCode> {
        switch self {
        case .vegetarian:
            return [.meat, .pork, .beef, .fish, .crustaceans, .molluscs, .gelatin]
        case .vegan:
            return DietPreset.vegetarian.warningCodes.union([.milk, .egg, .honey])
        case .glutenFree:
            return [.gluten]
        }
    }
}
