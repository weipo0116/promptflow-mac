import Foundation

/// Request and response formats of the Gemini Interactions API. Kept free of networking so it can be tested on its own.
enum GeminiWire {
    static let baseURL = URL(string: "https://generativelanguage.googleapis.com/v1beta/")!

    // MARK: Request

    private struct Body: Encodable {
        struct Config: Encodable {
            let thinking_level: String
        }
        let model: String
        let input: String
        let system_instruction: String
        let generation_config: Config?
        let stream = true
        /// Google keeps interactions by default. This opts every request out.
        let store = false
    }

    static func body(for request: AIRequest) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return try encoder.encode(Body(
            model: request.model,
            input: request.input,
            system_instruction: request.instructions,
            generation_config: supportsThinkingLevel(request.model)
                ? .init(thinking_level: request.thinksDeeper ? "medium" : "low")
                : nil
        ))
    }

    /// "low" and "medium" are documented for these families. Other models keep their own default.
    static func supportsThinkingLevel(_ model: String) -> Bool {
        ["gemini-3.5", "gemini-3.6", "gemini-3.7", "gemini-3.8", "gemini-4"].contains { model.hasPrefix($0) }
    }

    // MARK: Stream

    enum Event: Equatable {
        case text(String)
        case completed
        case ignored
    }

    private struct EventPayload: Decodable {
        struct Delta: Decodable {
            let type: String?
            let text: String?
        }
        struct Interaction: Decodable {
            let status: String?
        }
        let event_type: String?
        let delta: Delta?
        let interaction: Interaction?
        let error: ErrorBody?
    }

    /// Parses one line of the server-sent event stream.
    static func event(fromLine line: String, model: String) throws -> Event {
        guard line.hasPrefix("data:") else { return .ignored }
        let json = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        guard json != "[DONE]", let payload = try? JSONDecoder().decode(EventPayload.self, from: Data(json.utf8)) else {
            return .ignored
        }
        if let error = payload.error {
            throw self.error(status: error.code?.number, body: error, model: model)
        }
        switch payload.event_type {
        case "step.delta":
            guard payload.delta?.type == "text", let text = payload.delta?.text else { return .ignored }
            return .text(text)
        case "interaction.completed":
            guard let status = payload.interaction?.status, status != "completed" else { return .completed }
            throw AIError.interrupted
        default:
            return .ignored
        }
    }

    // MARK: Errors

    struct ErrorBody: Decodable {
        /// Google sends a number in some places and a name in others.
        enum Code: Decodable {
            case number(Int), name(String)

            init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()
                if let number = try? container.decode(Int.self) { self = .number(number) }
                else { self = .name(try container.decode(String.self)) }
            }

            var number: Int? { if case .number(let value) = self { value } else { nil } }
            var name: String? { if case .name(let value) = self { value } else { nil } }
        }
        struct Detail: Decodable {
            let reason: String?
            let retryDelay: String?
        }
        let code: Code?
        let message: String?
        let status: String?
        let details: [Detail]?
    }

    private struct ErrorEnvelope: Decodable {
        let error: ErrorBody
    }

    static func error(status: Int, data: Data, model: String) -> AIError {
        let decoder = JSONDecoder()
        let body = (try? decoder.decode(ErrorEnvelope.self, from: data))?.error
            ?? (try? decoder.decode([ErrorEnvelope].self, from: data))?.first?.error
        return error(status: status, body: body, model: model)
    }

    private static func error(status: Int?, body: ErrorBody?, model: String) -> AIError {
        let detail = body?.message ?? ""
        let names = [body?.status, body?.code?.name].compactMap { $0?.lowercased() }
        let reasons = body?.details?.compactMap(\.reason) ?? []

        if reasons.contains("API_KEY_INVALID") || detail.localizedCaseInsensitiveContains("api key not valid") {
            return .invalidKey
        }
        func matches(_ codes: [Int], _ keywords: [String]) -> Bool {
            if let status, codes.contains(status) { return true }
            return names.contains { name in keywords.contains { name.contains($0) } }
        }
        if matches([429], ["resource_exhausted", "rate_limit", "quota"]) {
            let delay = body?.details?.compactMap(\.retryDelay).first.flatMap { Double($0.replacingOccurrences(of: "s", with: "")) }
            return .rateLimited(retryAfter: delay.map { max(1, Int($0.rounded(.up))) })
        }
        if matches([401], ["unauthenticated"]) { return .invalidKey }
        if matches([402], ["payment_required"]) { return .outOfCredit }
        if matches([403], ["permission_denied"]) { return .permissionDenied(detail) }
        if matches([404], ["not_found"]) { return .modelUnavailable(model) }
        if matches([408, 504], ["timeout", "deadline"]) { return .timedOut }
        if names.contains(where: { $0.contains("safety") || $0.contains("blocked") || $0.contains("prohibited") }) { return .blocked }
        if matches([400], ["invalid_argument", "invalid_request", "failed_precondition"]) { return .badRequest(detail) }
        if let status, status >= 500 { return .server(status) }
        if matches([], ["unavailable", "overloaded", "internal"]) { return .server(503) }
        return .unknown(detail)
    }

    // MARK: Models

    struct ModelPage: Decodable {
        struct Entry: Decodable {
            let name: String
            let displayName: String?
            let supportedGenerationMethods: [String]?
        }
        let models: [Entry]?
        let nextPageToken: String?
    }

    /// Keeps the general text models and drops the ones built for images, speech and other special uses.
    static func textModels(from entries: [ModelPage.Entry]) -> [AIModel] {
        let special = ["image", "tts", "audio", "live", "embedding", "robotics", "computer-use", "omni", "transcribe", "translate", "customtools"]
        return entries.compactMap { entry in
            let id = entry.name.replacingOccurrences(of: "models/", with: "")
            guard id.hasPrefix("gemini-"),
                  !special.contains(where: id.contains),
                  entry.supportedGenerationMethods?.contains("generateContent") ?? true
            else { return nil }
            return AIModel(id: id, name: entry.displayName ?? id)
        }
    }
}
