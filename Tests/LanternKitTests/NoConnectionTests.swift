import Foundation
import Testing

/// "Opens no network connection" is a third of the promise. This net reads every Swift file of `Sources/`, also what
/// only a Mac compiles, for the names of the usual ways to one: a net against a slip, and no proof against a call that
/// is hidden on purpose. It has no exception (plan 11, R2-5).
@Test func nothingOpensAConnection() throws {
    let sources = packageFolder.appending(path: "Sources")
    let names = try swiftFiles(below: sources)
    // The app, its parts and a command line program are all among them.
    #expect(
        Set(names).isSuperset(of: [
            "LanternKit/Mac/Processes.swift", "LanternOutside/LanternApp.swift", "app/main.swift",
            "readings/main.swift",
        ]))
    for name in names {
        let text = try String(contentsOf: sources.appending(path: name), encoding: .utf8)
        #expect(waysToConnect(in: text) == [], "\(name)")
    }
}

@Test(arguments: [
    "let (data, _) = try await URLSession.shared.data(from: address)",
    "import Network",
    "let line = NWConnection(host: host, port: 443, using: .tls)",
    "let file = socket(AF_INET, SOCK_STREAM, 0)",
    "let line = CFSocketCreate(nil, PF_INET, SOCK_STREAM, IPPROTO_TCP, 0, nil, nil)",
    "CFStreamCreatePairWithSocketToHost(nil, host, 80, &input, &output)",
    "getaddrinfo(host, nil, &hints, &found)",
    "let page = WKWebView(frame: .zero)",
    "AsyncImage(url: address)",
])
func aWayToOpenAConnectionIsFound(code: String) {
    #expect(!waysToConnect(in: code).isEmpty)
}

@Test(arguments: [
    "import SwiftUI", "/// A URLSession is no part of it.", "let sockets = PowerSockets()",
    "Image(nsImage: image)",
])
func whatOpensNoConnectionIsLeftAlone(code: String) {
    #expect(waysToConnect(in: code) == [])
}

private func waysToConnect(in source: String) -> [String] {
    let patterns = [
        #"\w*URLSession\w*"#,
        #"\bimport\s+(\w+\s+)?Network\b"#,
        #"\bNWConnection\w*"#,
        #"\bsocket\s*\("#,
        #"\bCFSocket\w*"#,
        #"\bCFStream\w*"#,
        #"\bgetaddrinfo\b"#,
        #"\bWKWebView\w*"#,
        #"\bAsyncImage\w*"#,
    ]
    return matches(of: patterns, in: source)
}
