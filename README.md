# Swift Ticket Parser · 點菜單文字解析

The Swift package takes text after OCR, strips quantities and prices, and matches the remaining lines against a supplied menu. Callers can provide aliases and lines to ignore. The demo runs offline with a synthetic menu.

這是從 iPhone 抓碼助手抽出的文字比對功能。程式保留清理後的原文，再用正規化後的文字找候選菜名。下表使用測試用的兩筆菜名和四行模擬輸入，沒有使用餐廳訂單。

| 模擬輸入 | 清理後保留的文字 | 比對結果 |
| --- | --- | --- |
| `Table 12` | — | 排除桌號 |
| `１ × 牛肉麵` | 牛肉麵 | 牛肉麵 |
| `少辣` | — | 排除口味備註 |
| `2份 多春鱼` | 多春鱼 | 多春魚 |

## Try it

Use Swift 5.9+ on macOS 13+. Run the example or pass one argument per line.

```sh
swift run ticket-demo
swift run ticket-demo '１ × 牛肉麵' '少辣' '2份 多春鱼'
swift test
```

Both demo commands print the following lines.

```text
牛肉麵 → 牛肉麵
多春鱼 → 多春魚
```

## Use the library

```swift
import TicketKit

let parser = TicketParser(menu: ["牛肉麵", "多春魚"])
let items = parser.parse("１ × 牛肉麵\n少辣\n2份 多春鱼")
print(items.map(\.matches))  // [["牛肉麵"], ["多春魚"]]
```

## Matching and review

- [Line filtering](Sources/TicketKit/TicketLines.swift) removes prices and quantities. A valid name or alias can override a short modifier prefix. An alias pointing to a removed dish cannot.
- [Normalization](Sources/TicketKit/TextNormalizer.swift) folds width and character variants while keeping the cleaned OCR line available for review.
- [Matching](Sources/TicketKit/DishMatcher.swift) uses approximate substring search. Longer, more distinctive matches score higher. The matcher resolves overlapping hits and keeps lower-confidence suggestions separate.
- [Public API](Sources/TicketKit/TicketParser.swift) returns items in input order. A plausible line with no accepted match gets an empty `matches` array. Use `alternatives` for manual review.

[Tests](Tests/TicketKitTests/TicketTests.swift) include 13 line-filtering cases plus end-to-end examples for aliases, unknown text, overlapping prefix rules and OCR errors. The package starts with text, so these tests measure parser behavior only. No receipts, restaurant menu, camera integration or language-model calls are included.
