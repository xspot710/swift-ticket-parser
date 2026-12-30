// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "swift-ticket-parser",
    platforms: [.macOS(.v13), .iOS(.v16)],
    products: [
        .library(name: "TicketKit", targets: ["TicketKit"]),
        .executable(name: "ticket-demo", targets: ["ticket-demo"])
    ],
    targets: [
        .target(name: "TicketKit"),
        .executableTarget(name: "ticket-demo", dependencies: ["TicketKit"]),
        .testTarget(name: "TicketKitTests", dependencies: ["TicketKit"])
    ]
)
