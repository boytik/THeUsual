import Foundation
import Observation
import UIKit

@Observable
final class Store {
    private(set) var data: AppData
    private let url: URL
    private let photosDir: URL
    @ObservationIgnored private var photoCache: [UUID: UIImage] = [:]
    /// Bumped on every photo change so views reading photos re-render.
    private(set) var photoRevision = 0

    init(fileName: String = "the-usual.json") {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        url = dir.appendingPathComponent(fileName)
        photosDir = dir.appendingPathComponent("photos", isDirectory: true)
        try? FileManager.default.createDirectory(at: photosDir, withIntermediateDirectories: true)
        if let raw = try? Data(contentsOf: url), let decoded = try? JSONDecoder().decode(AppData.self, from: raw) {
            data = decoded
        } else {
            data = AppData()
        }
    }

    private func save() {
        do {
            let raw = try JSONEncoder().encode(data)
            try raw.write(to: url, options: [.atomic, .completeFileProtection])
        } catch {
            assertionFailure("Store save failed: \(error)")
        }
    }

    private func mutate(_ change: (inout AppData) -> Void) {
        change(&data)
        save()
    }

    // MARK: Lookups

    var people: [Person] { data.people }
    var places: [Place] { data.places }
    var circles: [PeopleGroup] { data.circles }
    var runs: [Run] { data.runs.sorted { $0.date > $1.date } }
    var reminders: [Reminder] { data.reminders }

    func person(_ id: UUID) -> Person? { data.people.first { $0.id == id } }
    func place(_ id: UUID) -> Place? { data.places.first { $0.id == id } }
    func usuals(for personId: UUID) -> [Usual] { data.usuals.filter { $0.personId == personId } }
    func usual(personId: UUID, placeId: UUID) -> Usual? {
        data.usuals.first { $0.personId == personId && $0.placeId == placeId }
    }
    func usualCount(at placeId: UUID) -> Int { data.usuals.filter { $0.placeId == placeId }.count }
    func members(of circleId: UUID) -> [Person] { data.people.filter { $0.circleIds.contains(circleId) } }

    /// Runs joined in the last 30 days.
    func frequency(of personId: UUID, now: Date = .now) -> Int {
        let since = now.addingTimeInterval(-30 * 86_400)
        return data.runs.filter { $0.date >= since && $0.lines.contains { $0.personId == personId } }.count
    }

    var me: Person? { data.meId.flatMap(person) }
    func isMe(_ id: UUID) -> Bool { data.meId == id }

    /// You first, then favorites, then by 30-day frequency, then alphabetically.
    var sortedPeople: [Person] {
        let freq = Dictionary(uniqueKeysWithValues: data.people.map { ($0.id, frequency(of: $0.id)) })
        return data.people.sorted {
            if isMe($0.id) != isMe($1.id) { return isMe($0.id) }
            if $0.isFavorite != $1.isFavorite { return $0.isFavorite }
            if freq[$0.id] != freq[$1.id] { return freq[$0.id, default: 0] > freq[$1.id, default: 0] }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }

    func lastRun(at placeId: UUID) -> Run? { runs.first { $0.placeId == placeId } }
    func runs(at placeId: UUID) -> [Run] { runs.filter { $0.placeId == placeId } }
    func usuals(at placeId: UUID) -> [Usual] {
        let order = Dictionary(uniqueKeysWithValues: sortedPeople.enumerated().map { ($1.id, $0) })
        return data.usuals.filter { $0.placeId == placeId && order[$0.personId] != nil }
            .sorted { order[$0.personId, default: 0] < order[$1.personId, default: 0] }
    }

    /// Items ordered at a place across all saved runs, most frequent first.
    func popularItems(at placeId: UUID) -> [Round.Total] {
        Round(placeId: placeId, lines: runs(at: placeId).flatMap(\.lines)).totals
    }

    /// Places with recent activity first, then by number of usuals, then by name.
    var sortedPlaces: [Place] {
        data.places.sorted {
            let a = lastRun(at: $0.id)?.date ?? .distantPast, b = lastRun(at: $1.id)?.date ?? .distantPast
            if a != b { return a > b }
            let ua = usualCount(at: $0.id), ub = usualCount(at: $1.id)
            if ua != ub { return ua > ub }
            return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
    }
    func lastRunDate(of personId: UUID) -> Date? { runs.first { $0.lines.contains { $0.personId == personId } }?.date }
    func runsThisMonth(now: Date = .now) -> Int {
        let since = now.addingTimeInterval(-30 * 86_400)
        return data.runs.filter { $0.date >= since }.count
    }

    /// Plain-text card with someone's usuals, for sharing.
    func shareCard(for personId: UUID) -> String {
        guard let p = person(personId) else { return "" }
        var out = [isMe(personId) ? "My usual orders" : "\(p.name)'s usual orders", ""]
        for u in usuals(for: personId) {
            var row = "• \(place(u.placeId)?.name ?? "Somewhere"): \(u.order.summary)"
            if !u.order.note.isEmpty { row += " (\(u.order.note))" }
            out.append(row)
        }
        let flags = p.flags.map(\.title) + p.noGoItems.map { "No \($0)" }
        if !flags.isEmpty { out += ["", "Heads up: " + flags.joined(separator: ", ")] }
        out += ["", "Saved with The Usual"]
        return out.joined(separator: "\n")
    }

    /// The usual shown on a person card: from the place they ordered at most recently, else the first saved.
    func headlineUsual(for personId: UUID) -> Usual? {
        let mine = usuals(for: personId)
        for run in runs where run.lines.contains(where: { $0.personId == personId }) {
            if let u = mine.first(where: { $0.placeId == run.placeId }) { return u }
        }
        return mine.first
    }

    // MARK: People

    func nextColorIndex() -> Int { data.people.count % DS.avatarPalette.count }

    func upsert(_ person: Person) {
        mutate { d in
            if let i = d.people.firstIndex(where: { $0.id == person.id }) { d.people[i] = person } else { d.people.append(person) }
        }
    }

    func deletePerson(_ id: UUID) {
        setPhoto(nil, for: id)
        mutate { d in
            d.people.removeAll { $0.id == id }
            d.usuals.removeAll { $0.personId == id }
            if d.meId == id { d.meId = nil }
        }
    }

    func setMe(_ person: Person) {
        upsert(person)
        mutate { $0.meId = person.id }
    }

    // MARK: Photos

    private func photoURL(_ id: UUID) -> URL { photosDir.appendingPathComponent("\(id.uuidString).jpg") }

    func photo(for id: UUID) -> UIImage? {
        _ = photoRevision
        if let cached = photoCache[id] { return cached }
        guard let image = UIImage(contentsOfFile: photoURL(id).path) else { return nil }
        photoCache[id] = image
        return image
    }

    /// Stores a JPEG downscaled to 600 pt on the long side; nil removes the photo.
    func setPhoto(_ image: UIImage?, for id: UUID) {
        photoCache[id] = nil
        if let image {
            let scaled = image.scaledDown(maxSide: 600)
            try? scaled.jpegData(compressionQuality: 0.8)?.write(to: photoURL(id), options: [.atomic, .completeFileProtection])
        } else {
            try? FileManager.default.removeItem(at: photoURL(id))
        }
        photoRevision += 1
    }

    func toggleFavorite(_ id: UUID) {
        mutate { d in
            if let i = d.people.firstIndex(where: { $0.id == id }) { d.people[i].isFavorite.toggle() }
        }
    }

    // MARK: Usuals

    func upsert(_ usual: Usual) {
        mutate { d in
            if let i = d.usuals.firstIndex(where: { $0.id == usual.id }) {
                d.usuals[i] = usual
            } else if let i = d.usuals.firstIndex(where: { $0.personId == usual.personId && $0.placeId == usual.placeId }) {
                d.usuals[i].order = usual.order
            } else {
                d.usuals.append(usual)
            }
        }
    }

    func deleteUsual(_ id: UUID) { mutate { $0.usuals.removeAll { $0.id == id } } }

    // MARK: Places

    @discardableResult
    func upsert(_ place: Place) -> Place {
        mutate { d in
            if let i = d.places.firstIndex(where: { $0.id == place.id }) { d.places[i] = place } else { d.places.append(place) }
        }
        return place
    }

    /// Returns an existing place with the same name (case-insensitive) instead of creating a duplicate.
    func findOrCreatePlace(name: String, kind: PlaceKind) -> Place {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        if let existing = data.places.first(where: { $0.name.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return existing
        }
        return upsert(Place(name: trimmed, kind: kind))
    }

    func deletePlace(_ id: UUID) {
        mutate { d in
            d.places.removeAll { $0.id == id }
            d.usuals.removeAll { $0.placeId == id }
            d.runs.removeAll { $0.placeId == id }
            for i in d.reminders.indices where d.reminders[i].placeId == id { d.reminders[i].placeId = nil }
        }
    }

    // MARK: Circles

    func upsert(_ circle: PeopleGroup) {
        mutate { d in
            if let i = d.circles.firstIndex(where: { $0.id == circle.id }) { d.circles[i] = circle } else { d.circles.append(circle) }
        }
    }

    func deleteCircle(_ id: UUID) {
        mutate { d in
            d.circles.removeAll { $0.id == id }
            for i in d.people.indices { d.people[i].circleIds.removeAll { $0 == id } }
        }
    }

    // MARK: Runs

    func save(_ run: Run) { mutate { $0.runs.append(run) } }
    func deleteRun(_ id: UUID) { mutate { $0.runs.removeAll { $0.id == id } } }

    // MARK: Reminders

    func upsert(_ reminder: Reminder) {
        mutate { d in
            if let i = d.reminders.firstIndex(where: { $0.id == reminder.id }) { d.reminders[i] = reminder } else { d.reminders.append(reminder) }
        }
    }

    func deleteReminder(_ id: UUID) { mutate { $0.reminders.removeAll { $0.id == id } } }

    // MARK: Reset

    func eraseAll() {
        try? FileManager.default.removeItem(at: photosDir)
        try? FileManager.default.createDirectory(at: photosDir, withIntermediateDirectories: true)
        photoCache = [:]
        photoRevision += 1
        mutate { $0 = AppData() }
    }

    func loadSample() {
        let coffee = Place(name: "Corner Coffee", kind: .coffee, address: "120 Main St", note: "Oat milk is extra. Ask for a carrier for 4+ drinks.",
                           menu: ["Latte", "Flat white", "Cappuccino", "Cold brew"])
        let lunch = Place(name: "Green Bowl", kind: .lunch, menu: ["Falafel bowl", "Chicken wrap", "Soup of the day"])
        let office = PeopleGroup(name: "Office")
        var ana = Person(name: "Ana Torres", colorIndex: 0, isFavorite: true, flags: [.vegan], circleIds: [office.id])
        ana.noGoItems = ["cilantro"]
        let ben = Person(name: "Ben Park", colorIndex: 1, flags: [.nutAllergy], circleIds: [office.id])
        let chloe = Person(name: "Chloe Martin", colorIndex: 2, flags: [.glutenFree], circleIds: [office.id])
        mutate { d in
            d.places += [coffee, lunch]
            d.circles.append(office)
            d.people += [ana, ben, chloe]
            d.usuals += [
                Usual(personId: ana.id, placeId: coffee.id, order: OrderItem(item: "Latte", size: "Large", modifiers: ["Oat milk"])),
                Usual(personId: ben.id, placeId: coffee.id, order: OrderItem(item: "Latte", size: "Large", modifiers: ["Oat milk"])),
                Usual(personId: chloe.id, placeId: coffee.id, order: OrderItem(item: "Flat white", size: "Regular", modifiers: ["Extra shot"])),
                Usual(personId: ana.id, placeId: lunch.id, order: OrderItem(item: "Falafel bowl", modifiers: ["No feta"], note: "Dressing on the side")),
                Usual(personId: ben.id, placeId: lunch.id, order: OrderItem(item: "Chicken wrap")),
            ]
        }
    }
}

extension UIImage {
    func scaledDown(maxSide: CGFloat) -> UIImage {
        let longest = max(size.width, size.height)
        guard longest > maxSide else { return self }
        let factor = maxSide / longest
        let target = CGSize(width: size.width * factor, height: size.height * factor)
        return UIGraphicsImageRenderer(size: target).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }
}
