import Foundation

/// 一道菜在單子上的比對結果。
struct MatchCandidate: Identifiable {
    let dish: Dish
    /// 分數：關鍵字越長、越精準、越獨特 → 越高
    let score: Double
    /// 0…1，1 代表單子上有一模一樣的字
    let similarity: Double
    /// 對到的是哪個關鍵字
    let keyword: String
    /// 在整理後的單子文字中的位置（用來判斷單子上的順序、去掉重疊）
    let range: Range<Int>
    /// 對到的是「你教過的叫法」
    var isLearned = false

    var id: String { dish.id }
    var isExact: Bool { similarity >= 0.999 }
}

struct MatchResult {
    /// 判斷為「這張單上的菜」，依單子上的順序
    let detected: [MatchCandidate]
    /// 其他可能（分數高到低）
    let others: [MatchCandidate]

    static let empty = MatchResult(detected: [], others: [])

    var best: MatchCandidate? { detected.max { $0.score < $1.score } }
    var isEmpty: Bool { detected.isEmpty && others.isEmpty }

    /// 全部都是一字不差、而且夠長的對中 → 不需要再問語言模型
    var isConfident: Bool {
        !detected.isEmpty && detected.allSatisfy { $0.isExact && $0.score >= 2.5 }
    }
}

/// 你教過的叫法：單子上的某行字 → 某道菜（dish 是 nil 代表「這行不是菜」）
struct LearnedAlias: Codable, Hashable {
    let text: String
    let dish: String?
}

/// 用「近似子字串比對」找出單子上出現的菜名。
///
/// 每道菜有多個關鍵字（可含繁簡寫法）。對每個關鍵字，在單子文字裡找
/// 編輯距離最小的子字串（容許相機辨識錯字），再依關鍵字長度、相似度、獨特性給分。
final class DishMatcher: @unchecked Sendable {
    private struct Keyword {
        let original: String
        let scalars: [UInt32]
        /// 這個關鍵字有多獨特（1 = 只屬於一道菜）
        let specificity: Double
        var isLearned = false
        var isASCII: Bool { scalars.allSatisfy { $0 < 128 } }
    }

    private struct Entry {
        let dish: Dish
        let keywords: [Keyword]
    }

    private let entries: [Entry]
    /// Only full dish names and explicitly learned aliases override a modifier prefix.
    let knownNames: Set<String>
    /// 你說過「不是菜」的行
    private let ignoredKeys: Set<String>
    private static let lineBreak: UInt32 = 0x1F

    /// 至少要到這個分數才算「單子上有這道菜」
    static let detectThreshold = 1.5
    /// 「其他可能」最低分數
    static let candidateThreshold = 0.5

    /// aliases：key 是 TextNormalizer.normalize 過的那行字
    init(dishes: [Dish], aliases: [String: LearnedAlias] = [:]) {
        let usable = dishes.filter { !$0.isReference }
        let dishNames = Set(usable.map(\.name))
        let learned = aliases.compactMap { key, alias -> String? in
            guard let dish = alias.dish, dishNames.contains(dish) else { return nil }
            return key
        }
        knownNames = Set(dishNames.map(TextNormalizer.normalize)).union(learned)
        ignoredKeys = Set(aliases.filter { $0.value.dish == nil }.keys)

        // 每道菜的（去重後）關鍵字：(原文, 整理後)
        let perDish: [(Dish, [(String, String)])] = usable.map { dish in
            var seen = Set<String>()
            var list: [(String, String)] = []
            for k in [dish.name] + dish.keywords {
                let n = TextNormalizer.normalize(k)
                guard !n.isEmpty, seen.insert(n).inserted else { continue }
                list.append((k, n))
            }
            return (dish, list)
        }

        // 獨特性：有幾道菜的關鍵字「包含」這個字串
        func dishCount(containing k: String) -> Int {
            perDish.reduce(0) { acc, item in
                acc + (item.1.contains { $0.1.contains(k) } ? 1 : 0)
            }
        }

        entries = perDish.map { dish, list in
            let kws = list.map { original, normalized -> Keyword in
                Keyword(original: original,
                        scalars: normalized.unicodeScalars.map(\.value),
                        specificity: 1.0 / Double(max(1, dishCount(containing: normalized))))
            }
            // 你教過的叫法：一定只屬於這道菜，分數加倍
            let learned = aliases
                .filter { $0.value.dish == dish.name && !$0.key.isEmpty }
                .map { key, alias in
                    Keyword(original: alias.text, scalars: key.unicodeScalars.map(\.value), specificity: 2, isLearned: true)
                }
            return Entry(dish: dish, keywords: kws + learned)
        }
    }

    func isIgnored(_ key: String) -> Bool { ignoredKeys.contains(key) }

    /// 跟 text 共用字比較多的菜（越少見的字分數越高），給語言模型當候選。
    func sharedCharacterCandidates(_ text: String, limit: Int) -> [Dish] {
        let chars = Set(TextNormalizer.normalize(text).unicodeScalars.map(\.value).filter { $0 >= 0x3400 })
        guard !chars.isEmpty else { return [] }
        let dishChars: [(Dish, Set<UInt32>)] = entries.map { e in
            (e.dish, Set(e.keywords.filter { !$0.isLearned }.flatMap(\.scalars)))
        }
        var freq: [UInt32: Int] = [:]
        for (_, cs) in dishChars { for c in cs where chars.contains(c) { freq[c, default: 0] += 1 } }
        var scored: [(dish: Dish, score: Double)] = []
        for (dish, cs) in dishChars {
            var score = 0.0
            for c in cs.intersection(chars) { score += 1.0 / Double(freq[c] ?? 1) }
            if score > 0 { scored.append((dish, score)) }
        }
        scored.sort { $0.score > $1.score }
        return scored.prefix(limit).map(\.dish)
    }

    /// lines：相機辨識出來的每一行文字
    func match(lines: [String]) -> MatchResult {
        var text: [UInt32] = []
        for line in lines {
            let s = TextNormalizer.scalars(line)
            guard !s.isEmpty else { continue }
            if !text.isEmpty { text.append(Self.lineBreak) }
            text.append(contentsOf: s)
        }
        guard !text.isEmpty else { return .empty }

        var all: [MatchCandidate] = []
        for entry in entries {
            var best: MatchCandidate?
            for kw in entry.keywords {
                let m = kw.scalars.count
                guard let hit = Self.approximateSearch(pattern: kw.scalars, text: text, maxErrors: Self.allowedErrors(m)) else { continue }
                let sim = 1.0 - Double(hit.distance) / Double(m)
                var score = Double(m) * sim * sim * kw.specificity
                // 純英文關鍵字（例如 serve 會對到 Server）只能當「其他可能」
                if kw.isASCII && !kw.isLearned { score = min(score, Self.detectThreshold * 0.6) }
                let cand = MatchCandidate(dish: entry.dish, score: score, similarity: sim, keyword: kw.original,
                                          range: hit.start..<hit.end, isLearned: kw.isLearned)
                if let b = best {
                    if score > b.score || (score == b.score && cand.range.count > b.range.count) { best = cand }
                } else {
                    best = cand
                }
            }
            if let best { all.append(best) }
        }

        all.sort {
            if $0.score != $1.score { return $0.score > $1.score }
            return $0.dish.name < $1.dish.name
        }

        // 分數高的先選，跟已選的位置重疊一半以上就不算（例如「宮保雞」在「宮保雞撈麵」裡）
        var detected: [MatchCandidate] = []
        for c in all where c.score >= Self.detectThreshold {
            let overlaps = detected.contains { d in
                let inter = max(0, min(c.range.upperBound, d.range.upperBound) - max(c.range.lowerBound, d.range.lowerBound))
                return Double(inter) > 0.5 * Double(min(c.range.count, d.range.count))
            }
            if !overlaps { detected.append(c) }
        }
        let detectedIDs = Set(detected.map(\.id))
        let others = all
            .filter { !detectedIDs.contains($0.id) && $0.score >= Self.candidateThreshold }
            .prefix(8)

        detected.sort { $0.range.lowerBound < $1.range.lowerBound }
        return MatchResult(detected: detected, others: Array(others))
    }

    static func allowedErrors(_ length: Int) -> Int {
        switch length {
        case ...2: return 0
        case 3...4: return 1
        case 5...7: return 2
        default: return 3
        }
    }

    /// Sellers 演算法：找出 text 中和 pattern 編輯距離最小的子字串。
    /// 換行符號的代價很大，所以不會跨行對。
    static func approximateSearch(pattern p: [UInt32], text t: [UInt32], maxErrors: Int) -> (distance: Int, start: Int, end: Int)? {
        let m = p.count, n = t.count
        guard m > 0, n > 0 else { return nil }
        let big = 1000

        var prev = Array(0...m)
        var prevStart = [Int](repeating: 0, count: m + 1)
        var cur = [Int](repeating: 0, count: m + 1)
        var curStart = [Int](repeating: 0, count: m + 1)
        var best: (distance: Int, start: Int, end: Int)?

        for j in 1...n {
            let ch = t[j - 1]
            let isBreak = ch == lineBreak
            cur[0] = 0
            curStart[0] = j
            for i in 1...m {
                let sub = isBreak ? big : (p[i - 1] == ch ? 0 : 1)
                var v = prev[i - 1] + sub
                var s = prevStart[i - 1]
                let skipText = prev[i] + (isBreak ? big : 1)
                if skipText < v { v = skipText; s = prevStart[i] }
                let skipPattern = cur[i - 1] + 1
                if skipPattern < v { v = skipPattern; s = curStart[i - 1] }
                cur[i] = v
                curStart[i] = s
            }
            if cur[m] <= maxErrors, best == nil || cur[m] < best!.distance {
                best = (cur[m], curStart[m], j)
                if cur[m] == 0 { break }
            }
            swap(&prev, &cur)
            swap(&prevStart, &curStart)
        }
        return best
    }
}
