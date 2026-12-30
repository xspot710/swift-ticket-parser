import Foundation

struct Dish: Hashable, Sendable {
    let name: String
    var keywords: [String] = []
    var isReference = false
    var id: String { name }
}

/// Plain-text OCR post-processing. No network, photo or customer data is required.
public struct TicketParser {
    public struct Item: Equatable {
        public let line: String
        public let matches: [String]
        public let alternatives: [String]
    }

    private let matcher: DishMatcher

    /// Each alias maps an OCR spelling to one current menu item.
    /// Ignored lines take precedence over aliases.
    public init(menu: [String], aliases: [String: String] = [:], ignored: [String] = []) {
        let names = Set(menu.filter { !TextNormalizer.normalize($0).isEmpty })
        var learned: [String: LearnedAlias] = [:]
        for key in aliases.keys.sorted() {
            guard let name = aliases[key], names.contains(name) else { continue }
            let token = TextNormalizer.normalize(key)
            if !token.isEmpty { learned[token] = LearnedAlias(text: key, dish: name) }
        }
        for key in ignored {
            learned[TextNormalizer.normalize(key)] = LearnedAlias(text: key, dish: nil)
        }
        matcher = DishMatcher(dishes: names.sorted().map { Dish(name: $0) }, aliases: learned)
    }

    /// Preserve input order. Unknown lines are returned with an empty matches array.
    public func parse(_ text: String) -> [Item] {
        TicketLineParser.parse([text], knownNames: matcher.knownNames).compactMap { line in
            guard !matcher.isIgnored(line.key) else { return nil }
            let result = matcher.match(lines: [line.cleaned])
            return Item(line: line.cleaned, matches: result.detected.map(\.dish.name),
                        alternatives: result.others.map(\.dish.name))
        }
    }
}
