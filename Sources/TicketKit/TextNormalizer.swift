import Foundation

/// 把文字整理成比對用的形式：
/// 全形→半形、繁體→簡體（簡體是多對一，比較穩定）、英文大寫、去掉空白和標點。
enum TextNormalizer {
    private static let toSimplified = StringTransform("Hant-Hans")

    static func normalize(_ s: String) -> String {
        var t = s.precomposedStringWithCompatibilityMapping
        t = t.applyingTransform(toSimplified, reverse: false) ?? t
        t = t.uppercased()
        let kept = t.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) }
        return String(String.UnicodeScalarView(kept))
    }

    static func scalars(_ s: String) -> [UInt32] {
        normalize(s).unicodeScalars.map(\.value)
    }
}
