import Foundation
import Testing

@testable import LanternKit

// The file that a service names is the service's to choose: it is opened only when it is a plain file, and a definition
// only when it is small (plan 11, R1-4).

private let text = """
    <?xml version="1.0" encoding="UTF-8"?>
    <plist version="1.0"><dict><key>RunAtLoad</key><true/></dict></plist>
    """
private let plain = ServiceDefinition(runsAtLoad: true)

/// A definition of so many bytes, which the spaces behind it fill.
private func definition(of bytes: Int) -> Data {
    Data((text + String(repeating: " ", count: bytes - text.utf8.count)).utf8)
}

private func read(_ file: URL) -> ServiceDefinition? {
    PlistDefinitionReader().read(file.path).value
}

/// A named pipe answers no opening until somebody writes into it: one that is opened so would hold the asker for good,
/// and with it every question after it.
@Test(.timeLimit(.minutes(2)))
func aNamedPipeIsNoDefinitionAndHoldsNothingUp() async throws {
    let folder = try TemporaryFolder()
    let pipe = folder.url.appending(path: "com.acme.loom.plist")
    let file = folder.url.appending(path: "com.acme.warp.plist")
    try folder.write(Data(text.utf8), to: file)
    try #require(mkfifo(pipe.path, 0o600) == 0)
    // Lets go of a reader that waits on the pipe after all.
    defer {
        let writer = open(pipe.path, O_WRONLY | O_NONBLOCK)
        if writer >= 0 { close(writer) }
    }
    let asker = Asker<ServiceDefinition>(patience: .seconds(20))

    #expect(await asker.ask { read(pipe) } == nil)
    #expect(await asker.ask { read(file) } == plain)
}

@Test func aDefinitionOfMoreThanAMegabyteGivesNothing() throws {
    let folder = try TemporaryFolder()
    let most = folder.url.appending(path: "most.plist")
    let more = folder.url.appending(path: "more.plist")
    try folder.write(definition(of: 1_048_576), to: most)
    try folder.write(definition(of: 1_048_577), to: more)
    let link = folder.url.appending(path: "link.plist")
    try FileManager.default.createSymbolicLink(at: link, withDestinationURL: more)
    let linkToPlain = folder.url.appending(path: "plain.plist")
    try FileManager.default.createSymbolicLink(at: linkToPlain, withDestinationURL: most)

    #expect(read(most) == plain)
    #expect(read(linkToPlain) == plain)
    #expect(read(more) == nil)
    #expect(read(link) == nil)
}

@Test(arguments: ["/dev/null", "/", "/nowhere/com.acme.loom.plist"])
func whatIsNoPlainFileIsNoDefinition(path: String) {
    #expect(PlistDefinitionReader().read(path).value == nil)
}
