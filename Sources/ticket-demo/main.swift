import TicketKit

// Synthetic menu and OCR text for the command-line example.
let parser = TicketParser(menu: ["牛肉麵", "多春魚"])
let args = CommandLine.arguments.dropFirst()
let sample = """
Table 12
１ × 牛肉麵
少辣
2份 多春鱼
"""
let input = args.isEmpty ? sample : args.joined(separator: "\n")
for item in parser.parse(input) {
    let result = item.matches.isEmpty ? "?" : item.matches.joined(separator: ", ")
    print("\(item.line) → \(result)")
}
