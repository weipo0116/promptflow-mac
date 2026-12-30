import XCTest
@testable import PromptEnhancer

/// Talks to the real server with a key that cannot work.
final class LiveServerTests: XCTestCase {
    func testWrongKey() async {
        let provider = GeminiProvider()
        do { _ = try await provider.models(apiKey: "not-a-key"); XCTFail() } catch { print("LIVE models", error); XCTAssertEqual(error as? AIError, .invalidKey) }
        do { for try await _ in provider.stream(.init(model: "gemini-3.8-flash", instructions: "i", input: "x"), apiKey: "not-a-key") {}; XCTFail() }
        catch { print("LIVE stream", error); XCTAssertEqual(error as? AIError, .invalidKey) }
        var r = URLRequest(url: URL(string: "https://generativelanguage.googleapis.com/v1beta/interactions")!)
        r.httpMethod = "POST"; r.setValue("not-a-key", forHTTPHeaderField: "x-goog-api-key"); r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = try? GeminiWire.body(for: .init(model: "gemini-3.8-flash", instructions: "i", input: "x"))
        if let (d, resp) = try? await URLSession.shared.data(for: r) { XCTFail("LIVE RAW \((resp as! HTTPURLResponse).statusCode) \(String(decoding: d, as: UTF8.self).replacingOccurrences(of: "\n", with: " "))") }
    }
}
