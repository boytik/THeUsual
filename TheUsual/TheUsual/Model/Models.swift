import Foundation

enum DietaryFlag: String, Codable, CaseIterable, Identifiable {
    case vegetarian, vegan, glutenFree, dairyFree, nutAllergy, shellfishAllergy, halal, kosher, noCaffeine

    var id: String { rawValue }

    var title: String {
        switch self {
        case .vegetarian: "Vegetarian"
        case .vegan: "Vegan"
        case .glutenFree: "Gluten-free"
        case .dairyFree: "Dairy-free"
        case .nutAllergy: "Nut allergy"
        case .shellfishAllergy: "Shellfish allergy"
        case .halal: "Halal"
        case .kosher: "Kosher"
        case .noCaffeine: "No caffeine"
        }
    }

    var isAllergy: Bool { self == .nutAllergy || self == .shellfishAllergy }
}

enum PlaceKind: String, Codable, CaseIterable, Identifiable {
    case coffee, lunch, bar, other
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var symbol: String {
        switch self {
        case .coffee: "cup.and.saucer"
        case .lunch: "fork.knife"
        case .bar: "wineglass"
        case .other: "bag"
        }
    }
    var filledSymbol: String {
        switch self {
        case .coffee: "cup.and.saucer.fill"
        case .lunch: "fork.knife"
        case .bar: "wineglass.fill"
        case .other: "bag.fill"
        }
    }
    var placeholderName: String {
        switch self {
        case .coffee: "Corner Coffee"
        case .lunch: "Green Bowl"
        case .bar: "The Local"
        case .other: "Bakery"
        }
    }
    var suggestedMenu: [String] {
        switch self {
        case .coffee: ["Latte", "Cappuccino", "Flat white", "Americano", "Espresso", "Cold brew", "Matcha latte"]
        case .lunch: ["Salad", "Bowl", "Wrap", "Sandwich", "Soup"]
        case .bar: ["IPA", "Lager", "House red", "House white", "Gin & tonic", "Soda"]
        case .other: []
        }
    }
}

struct Place: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var kind: PlaceKind
    var address: String?
    var note: String?
    /// House items offered as quick picks when adding a usual here.
    var menu: [String]?

    var menuItems: [String] { menu ?? [] }
    var trimmedAddress: String? {
        let a = (address ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return a.isEmpty ? nil : a
    }
    var mapsURL: URL? {
        guard let query = (trimmedAddress.map { "\(name), \($0)" })?
            .addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) else { return nil }
        return URL(string: "http://maps.apple.com/?q=\(query)")
    }
}

struct Person: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
    var colorIndex: Int
    var isFavorite = false
    var flags: [DietaryFlag] = []
    var noGoItems: [String] = []
    var notes = ""
    var circleIds: [UUID] = []
    var createdAt = Date()
    var phone: String?

    var firstName: String { name.split(separator: " ").first.map(String.init) ?? name }
    var trimmedPhone: String? {
        let digits = (phone ?? "").filter { $0.isNumber || $0 == "+" }
        return digits.isEmpty ? nil : digits
    }

    static func initials(of name: String) -> String {
        let parts = name.split(separator: " ").prefix(2)
        let letters = parts.compactMap { $0.first }.map(String.init).joined()
        return letters.isEmpty ? "?" : letters.uppercased()
    }

    var hasWarnings: Bool { flags.contains(where: \.isAllergy) || !noGoItems.isEmpty }
}

struct OrderItem: Codable, Hashable {
    var item: String
    var size: String = ""
    var modifiers: [String] = []
    var note: String = ""

    /// Grouping key: case/whitespace-insensitive, modifier order ignored, note excluded.
    var groupKey: String {
        let norm: (String) -> String = { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        let mods = modifiers.map(norm).filter { !$0.isEmpty }.sorted().joined(separator: "|")
        return [norm(item), norm(size), mods].joined(separator: "#")
    }

    var summary: String {
        var parts: [String] = []
        if !size.trimmingCharacters(in: .whitespaces).isEmpty { parts.append(size) }
        parts.append(item)
        var s = parts.joined(separator: " ")
        let mods = modifiers.filter { !$0.isEmpty }
        if !mods.isEmpty { s += ", " + mods.joined(separator: ", ") }
        return s
    }

    var isEmpty: Bool { item.trimmingCharacters(in: .whitespaces).isEmpty }
}

struct Usual: Codable, Identifiable, Hashable {
    var id = UUID()
    var personId: UUID
    var placeId: UUID
    var order: OrderItem
}

struct PeopleGroup: Codable, Identifiable, Hashable {
    var id = UUID()
    var name: String
}

struct RunLine: Codable, Hashable {
    var personId: UUID
    var order: OrderItem
}

struct Run: Codable, Identifiable, Hashable {
    var id = UUID()
    var placeId: UUID
    var date = Date()
    var lines: [RunLine]
}

struct Reminder: Codable, Identifiable, Hashable {
    var id = UUID()
    var title: String
    var placeId: UUID?
    var hour: Int
    var minute: Int
    /// Calendar weekday numbers, 1 = Sunday.
    var weekdays: [Int]
    var isEnabled = true
}

struct AppData: Codable {
    var people: [Person] = []
    var places: [Place] = []
    var usuals: [Usual] = []
    var circles: [PeopleGroup] = []
    var runs: [Run] = []
    var reminders: [Reminder] = []
    var meId: UUID?
}
