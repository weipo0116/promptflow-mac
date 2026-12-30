import AppKit
import Carbon.HIToolbox
import XCTest
@testable import PromptEnhancer

final class KeychainTests: XCTestCase {
    func testSaveReplaceAndRemove() throws {
        let keychain = Keychain(service: "PromptEnhancerTests-\(UUID().uuidString)")
        XCTAssertNil(keychain.key(for: "gemini"))
        try keychain.setKey("first", for: "gemini")
        try keychain.setKey("second", for: "gemini")
        XCTAssertEqual(keychain.key(for: "gemini"), "second")
        try keychain.removeKey(for: "gemini")
        XCTAssertNil(keychain.key(for: "gemini"))
        XCTAssertNoThrow(try keychain.removeKey(for: "gemini"))
    }
}

final class ShortcutTests: XCTestCase {
    func testTitles() {
        XCTAssertEqual(Shortcut.default.title, "⌥Space")
        XCTAssertEqual(Shortcut(keyCode: UInt32(kVK_ANSI_P), modifiers: UInt32(cmdKey | shiftKey)).title, "⇧⌘P")
    }

    func testRefusesCombinationsThatOtherAppsNeed() {
        XCTAssertNotNil(Shortcut(keyCode: UInt32(kVK_ANSI_C), modifiers: UInt32(cmdKey)).problem)
        XCTAssertNotNil(Shortcut(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(shiftKey)).problem)
        XCTAssertNil(Shortcut.default.problem)
    }

    func testFindsSystemShortcuts() {
        // ⌥⌘D shows and hides the Dock on every Mac.
        XCTAssertNotNil(Shortcut(keyCode: UInt32(kVK_ANSI_D), modifiers: UInt32(cmdKey | optionKey)).problem)
    }
}

/// Runs the provider against a stand-in server.
final class GeminiProviderTests: XCTestCase {
    private func provider(status: Int, body: String) -> GeminiProvider {
        StubServer.reply = (status, Data(body.utf8))
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubServer.self]
        return GeminiProvider(session: URLSession(configuration: configuration))
    }

    private let request = AIRequest(model: "gemini-3.8-flash", instructions: "i", input: "x")

    func testStreamsText() async throws {
        let provider = provider(status: 200, body: """
            event: step.delta
            data: {"index":0,"delta":{"text":"你","type":"text"},"event_type":"step.delta"}

            event: step.delta
            data: {"index":0,"delta":{"text":"好","type":"text"},"event_type":"step.delta"}

            event: interaction.completed
            data: {"interaction":{"status":"completed"},"event_type":"interaction.completed"}


            """)
        var text = ""
        for try await fragment in provider.stream(request, apiKey: "secret") { text += fragment }
        XCTAssertEqual(text, "你好")

        let sent = try XCTUnwrap(StubServer.lastRequest)
        XCTAssertEqual(sent.url?.absoluteString, "https://generativelanguage.googleapis.com/v1beta/interactions")
        XCTAssertEqual(sent.value(forHTTPHeaderField: "x-goog-api-key"), "secret")
    }

    func testReportsACutOffStream() async {
        let provider = provider(status: 200, body: #"data: {"delta":{"text":"半","type":"text"},"event_type":"step.delta"}"# + "\n")
        await assertStream(provider, throws: .interrupted)
    }

    func testReportsHTTPErrors() async {
        await assertStream(provider(status: 429, body: "{}"), throws: .rateLimited(retryAfter: nil))
    }

    private func assertStream(_ provider: GeminiProvider, throws expected: AIError) async {
        do {
            for try await _ in provider.stream(request, apiKey: "k") {}
            XCTFail("Expected \(expected)")
        } catch {
            XCTAssertEqual(error as? AIError, expected)
        }
    }
}

private final class StubServer: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var reply: (status: Int, body: Data) = (200, Data())
    nonisolated(unsafe) static var lastRequest: URLRequest?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        Self.lastRequest = request
        let response = HTTPURLResponse(url: request.url!, statusCode: Self.reply.status, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Self.reply.body)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
