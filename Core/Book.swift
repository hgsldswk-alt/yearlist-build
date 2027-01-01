import Foundation

public enum BookError: Error { case invalid, tooLarge, missingMedia }

public struct Memory: Codable, Identifiable, Equatable {
    public let id: UUID
    public var year: Int
    public var group: String
    public var prompt: Int?
    public var title: String
    public var note: String
    public var photo: UUID?
    public var selected: Bool

    public init(year: Int, group: String, title: String = "", prompt: Int? = nil, selected: Bool = true) {
        self.id = UUID()
        self.year = year
        self.group = group
        self.title = title
        self.prompt = prompt
        self.note = ""
        self.selected = selected
    }

    public func label(_ language: Tongue) -> String {
        if title.isEmpty, let i = prompt, Catalog.prompts.indices.contains(i) {
            return Catalog.prompts[i].text(language)
        }
        return title
    }

    public var key: String {
        if let i = prompt { return "\(year).\(i)" }
        return id.uuidString
    }
}

public struct Numbered: Identifiable, Equatable {
    public let number: Int
    public let item: Memory
    public var id: UUID { item.id }
    public var serial: String { String(format: "%03d", number) }
}

public struct Book: Codable, Equatable {
    public var years: [Int]
    public var active: Int
    public var included: [Int]
    public var groups: [String]
    public var names: [String: String] = [:]
    public var items: [Memory] = []

    public init(year: Int) {
        years = [year]
        active = year
        included = [year]
        groups = Catalog.groupIDs
        seed(year)
    }

    public static func defaultYear(_ date: Date = Date()) -> Int {
        let calendar = Calendar(identifier: .gregorian)
        let y = calendar.component(.year, from: date)
        return calendar.component(.month, from: date) == 1 ? y - 1 : y
    }

    private mutating func seed(_ year: Int) {
        for i in Catalog.prompts.indices {
            items.append(Memory(year: year, group: Catalog.groupIDs[i / 10], prompt: i, selected: false))
        }
    }

    public mutating func open(_ year: Int) {
        guard (1900...2200).contains(year) else { return }
        if !years.contains(year) {
            years.append(year)
            seed(year)
        }
        active = year
        included = [year]
    }

    public mutating func include(_ year: Int) {
        guard year != active, years.contains(year) else { return }
        if included.contains(year) { included.removeAll { $0 == year } }
        else { included.append(year) }
    }

    public var rangeLabel: String {
        included.sorted().map { String($0) }.joined(separator: " · ")
    }

    public func name(_ group: String, _ language: Tongue) -> String {
        if let custom = names[group] { return custom }
        guard let i = Catalog.groupIDs.firstIndex(of: group) else { return group }
        return Catalog.groups[i].text(language)
    }

    public mutating func addGroup(_ name: String) {
        let key = UUID().uuidString
        groups.append(key)
        names[key] = name
    }

    public mutating func upsert(_ item: Memory) {
        if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = item }
        else { items.insert(item, at: 0) }
    }

    public mutating func toggle(_ id: UUID) {
        if let i = items.firstIndex(where: { $0.id == id }) { items[i].selected.toggle() }
    }

    public static func lines(_ text: String) -> [String] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }

    public mutating func appendLines(_ lines: [String], group: String) {
        let y = active
        items.insert(contentsOf: lines.map { Memory(year: y, group: group, title: $0) }, at: 0)
    }

    public var visible: [Memory] {
        let scope = Set(included)
        let eligible = items.filter { $0.year == active || (scope.contains($0.year) && $0.selected) }
        let buckets = Dictionary(grouping: eligible, by: \.group)
        return groups.flatMap { key in
            (buckets[key] ?? []).sorted { $0.year < $1.year }
        }
    }

    public var numbered: [Numbered] {
        visible.filter(\.selected).enumerated().map { Numbered(number: $0.offset + 1, item: $0.element) }
    }

    public static func pages(_ rows: [Numbered], size: Int) -> [[Numbered]] {
        guard size > 0 else { return [] }
        return stride(from: 0, to: rows.count, by: size).map { i in
            Array(rows[i..<(i + min(size, rows.count - i))])
        }
    }

    public var media: Set<UUID> { Set(items.compactMap(\.photo)) }

    public func validate() throws {
        let allYears = Set(years), groupSet = Set(groups)
        guard allYears.count == years.count, years.allSatisfy({ (1900...2200).contains($0) }),
              included.contains(active), Set(included).isSubset(of: allYears),
              Set(included).count == included.count, groupSet.count == groups.count,
              Set(Catalog.groupIDs).isSubset(of: groupSet),
              Set(names.keys).isSubset(of: groupSet),
              groups.allSatisfy({ Catalog.groupIDs.contains($0) || names[$0] != nil }),
              names.values.allSatisfy({ !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && $0.count <= 24 }),
              Set(items.map(\.id)).count == items.count else { throw BookError.invalid }
        var seen = Set<String>()
        for item in items {
            guard allYears.contains(item.year), groupSet.contains(item.group),
                  item.title.isEmpty || !item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  item.title.count <= 80, item.note.count <= 160 else { throw BookError.invalid }
            if let prompt = item.prompt {
                guard Catalog.prompts.indices.contains(prompt), seen.insert(item.key).inserted else {
                    throw BookError.invalid
                }
            } else if item.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw BookError.invalid
            }
        }
        guard seen.count == years.count * Catalog.prompts.count else { throw BookError.invalid }
    }
}

public struct Backup: Codable {
    public let version: Int
    public var book: Book
    public var images: [String: Data]

    public init(book: Book, images: [String: Data]) {
        self.version = 1
        self.book = book
        self.images = images
    }

    public func verify() throws {
        guard version == 1 else { throw BookError.invalid }
        try book.validate()
        guard Set(images.keys) == Set(book.media.map { $0.uuidString }),
              images.values.allSatisfy({ !$0.isEmpty && $0.count <= 4_000_000 }) else {
            throw BookError.missingMedia
        }
    }

    public func data() throws -> Data {
        try verify()
        let data = try JSONEncoder().encode(self)
        guard data.count <= Self.limit else { throw BookError.tooLarge }
        return data
    }

    public static let limit = 96 * 1024 * 1024

    public static func decode(_ data: Data) throws -> Backup {
        guard data.count <= limit else { throw BookError.tooLarge }
        let backup = try JSONDecoder().decode(Self.self, from: data)
        try backup.verify()
        return backup
    }
}
