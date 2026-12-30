# Swift Ticket Parser · 點菜單文字解析

A Swift package for matching noisy OCR text to menu items. It handles Traditional and Simplified Chinese, full-width text, quantities, prices and user corrections. The demo uses a synthetic menu and runs offline.

「加辣」是備註，「加州卷」是菜名。如果先把「加」開頭的短句全部濾掉，後面的比對就永遠看不到這道菜。這個套件會先核對完整菜名與有效的別名。

| 模擬 OCR 輸入 | 進入比對的文字 | 結果 |
| --- | --- | --- |
| `Table 12` | — | 排除桌號 |
| `1 x 加州卷 $18.80` | 加州卷 | 加州卷 |
| `加辣` | — | 排除口味備註 |
| `2份 多春鱼` | 多春鱼 | 多春魚 |
| `多多麵` | 多多麵 | 牛肉麵，使用示例別名 |

## Try it

Use Swift 5.9+ on macOS 13+. From the repository root, run the example or pass one argument per OCR line.

```sh
swift run ticket-demo
swift run ticket-demo '1 x 加州卷 $18.80' '加辣' '多多麵'
swift test
```

## Use the library

```swift
import TicketKit

let parser = TicketParser(
    menu: ["加州卷", "多春魚", "牛肉麵"],
    aliases: ["多多麵": "牛肉麵"],
    ignored: ["外帶餐具"]
)
let items = parser.parse("2份 多春鱼\n加辣\n加州卷")
print(items.map(\.matches))  // [["多春魚"], ["加州卷"]]
```

## Matching and review

- [Line filtering](Sources/TicketKit/TicketLines.swift) removes prices and quantities. A valid name or alias can override a short modifier prefix. An alias pointing to a removed dish cannot.
- [Normalization](Sources/TicketKit/TextNormalizer.swift) folds width and character variants while keeping the cleaned OCR line available for review.
- [Matching](Sources/TicketKit/DishMatcher.swift) uses approximate substring search. Longer, more distinctive matches score higher. The matcher resolves overlapping hits and keeps lower-confidence suggestions separate.
- [Public API](Sources/TicketKit/TicketParser.swift) returns items in input order. A plausible line with no accepted match gets an empty `matches` array. Use `alternatives` for manual review.

[Tests](Tests/TicketKitTests/TicketTests.swift) include 13 line-filtering cases plus end-to-end examples for aliases, unknown text, overlapping prefix rules and OCR errors. The package starts with text, so these tests measure parser behavior only. No receipts, restaurant menu, camera integration or language-model calls are included.
