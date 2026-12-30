import TicketKit

let parser = TicketParser(menu: ["加州卷", "多春魚", "牛肉麵"], aliases: ["多多麵": "牛肉麵"])
let args = CommandLine.arguments.dropFirst()
let sample = """
Table 12
1 x 加州卷 $18.80
加辣
2份 多春鱼
多多麵
"""
let input = args.isEmpty ? sample : args.joined(separator: "\n")
for item in parser.parse(input) {
    let result = item.matches.isEmpty ? "?" : item.matches.joined(separator: ", ")
    print("\(item.line) → \(result)")
}
