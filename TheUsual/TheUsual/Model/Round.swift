import Foundation

/// A round being assembled in Run mode: who is in, and what each of them gets today.
struct Round {
    struct Total: Identifiable, Hashable {
        var id: String { key }
        let key: String
        let order: OrderItem
        let count: Int
    }

    struct Warning: Identifiable, Hashable {
        var id: String { "\(personId)-\(text)" }
        let personId: UUID
        let personName: String
        let text: String
    }

    var placeId: UUID
    var lines: [RunLine]

    var filledLines: [RunLine] { lines.filter { !$0.order.isEmpty } }

    func missing() -> [UUID] { lines.filter { $0.order.isEmpty }.map(\.personId) }

    /// Identical orders grouped and counted; notes are not part of the grouping.
    var totals: [Total] {
        var counts: [String: (OrderItem, Int)] = [:]
        var order: [String] = []
        for line in filledLines {
            let key = line.order.groupKey
            if let existing = counts[key] {
                counts[key] = (existing.0, existing.1 + 1)
            } else {
                var display = line.order
                display.note = ""
                counts[key] = (display, 1)
                order.append(key)
            }
        }
        return order.map { Total(key: $0, order: counts[$0]!.0, count: counts[$0]!.1) }
            .sorted { $0.count > $1.count }
    }

    func warnings(people: [UUID: Person]) -> [Warning] {
        var result: [Warning] = []
        for line in lines {
            guard let p = people[line.personId] else { continue }
            for flag in p.flags where flag.isAllergy {
                result.append(Warning(personId: p.id, personName: p.name, text: flag.title))
            }
            let orderText = (line.order.summary + " " + line.order.note).lowercased()
            for item in p.noGoItems where !item.isEmpty {
                let conflict = orderText.contains(item.lowercased()) && !orderText.contains("no \(item.lowercased())")
                result.append(Warning(personId: p.id, personName: p.name,
                                      text: conflict ? "Order mentions \(item)!" : "No \(item)"))
            }
        }
        return result
    }

    func shareText(placeName: String, people: [UUID: Person], date: Date = .now) -> String {
        var out: [String] = []
        out.append("\(placeName) run · \(date.formatted(date: .abbreviated, time: .shortened))")
        out.append("")
        out.append("TOTAL")
        for t in totals { out.append("\(t.count)× \(t.order.summary)") }
        out.append("")
        out.append("WHO GETS WHAT")
        for line in filledLines {
            let name = people[line.personId]?.name ?? "Someone"
            var row = "• \(name): \(line.order.summary)"
            if !line.order.note.isEmpty { row += " (\(line.order.note))" }
            out.append(row)
        }
        let warns = warnings(people: people)
        if !warns.isEmpty {
            out.append("")
            out.append("HEADS UP")
            for w in warns { out.append("⚠︎ \(w.personName): \(w.text)") }
        }
        return out.joined(separator: "\n")
    }
}
