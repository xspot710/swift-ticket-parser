import Foundation

/// 點菜單上的一行（已去掉數量、價錢等）
struct TicketLine: Identifiable, Hashable {
    let id: Int
    let raw: String
    /// 去掉數量／價錢後的文字，例如「1 x 宫保鸡丁 $18.80」→「宫保鸡丁」
    let cleaned: String

    /// 比對、記憶用的 key（繁簡統一、去空白標點）
    var key: String { TextNormalizer.normalize(cleaned) }
}

/// 把辨識到的文字拆成「可能是菜」的行，過濾掉桌號、時間、價錢、口味備註等。
enum TicketLineParser {
    static func parse(_ lines: [String], knownNames: Set<String> = []) -> [TicketLine] {
        let split = lines
            .flatMap { $0.split(whereSeparator: \.isNewline).map(String.init) }
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        return split.enumerated().compactMap { index, raw in
            let cleaned = clean(raw)
            return isDishLike(cleaned, knownNames: knownNames) ? TicketLine(id: index, raw: raw, cleaned: cleaned) : nil
        }
    }

    private static let stripPatterns = [
        #"^\s*\d+\s*[xX×*](?![A-Za-z])\s*"#,        // 1 x 、2x、1×（不會吃掉「1 XO醬」的 X）
        #"^\s*[xX×*]\s*\d+\s*"#,                     // x2
        #"^\s*\d+\s*(份|個|碗|盤|例|客|位)\s*"#,       // 2份
        #"^\s*\d+\s*[\.\)、:：]\s*"#,                  // 1. 1) 1、
        #"^\s*\d+\s+"#,                              // 「1 麻婆豆腐」
        #"\s*[xX×*]\s*\d+\s*$"#,                     // 姜葱虾球 x1
        #"\s*\d+\s*(份|個|碗|盤|例|客)\s*$"#,
        #"\s*[$＄]?\s*\d+(\.\d+)?\s*$"#,             // 價錢、結尾數量
    ]

    static func clean(_ s: String) -> String {
        var t = s.precomposedStringWithCompatibilityMapping
        for _ in 0..<2 {
            for p in stripPatterns {
                t = t.replacingOccurrences(of: p, with: "", options: .regularExpression)
            }
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }

    private static let noiseWords = [
        "桌", "枱", "檯", "台號", "TABLE", "SERVER", "服務", "時間", "日期", "TOTAL", "合計", "小計", "總計", "总计", "合计",
        "找零", "現金", "现金", "CASH", "ORDER", "單號", "单号", "電話", "电话", "TEL", "人數", "人数", "GUEST", "PAX",
        "KITCHEN", "收銀", "收银", "謝謝", "谢谢", "THANK", "PRINT", "列印", "打印", "DINE", "TAKEAWAY", "TAKE AWAY",
    ]
    private static let modifierPattern = #"^(少|多|走|加|免|去|微|不要|要|另|分開|分开|打包|改|換|换|唔要)"#

    static func isDishLike(_ s: String, knownNames: Set<String> = []) -> Bool {
        let upper = s.uppercased()
        // 英文雜訊字要整個字對到（不然 CASHEW 會被當成 CASH）
        if noiseWords.contains(where: { w in
            w.unicodeScalars.allSatisfy(\.isASCII)
                ? upper.range(of: "\\b\(w)\\b", options: .regularExpression) != nil
                : upper.contains(w)
        }) { return false }
        let cjk = s.unicodeScalars.filter { (0x3400...0x9FFF).contains($0.value) || (0xF900...0xFAFF).contains($0.value) }.count
        let letters = s.unicodeScalars.filter { CharacterSet.letters.contains($0) && $0.isASCII }.count
        // 「少辣」「走蔥」「加辣」這種口味備註
        if cjk <= 4, s.range(of: modifierPattern, options: .regularExpression) != nil,
           !knownNames.contains(TextNormalizer.normalize(s)) { return false }
        return cjk >= 2 || letters >= 4 || (cjk >= 1 && letters >= 1)
    }
}
