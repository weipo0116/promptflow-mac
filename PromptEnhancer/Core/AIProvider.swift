import Foundation

struct AIModel: Codable, Hashable, Identifiable, Sendable {
    let id: String
    let name: String
}

struct AIRequest: Equatable, Sendable {
    var model: String
    var instructions: String
    var input: String
    /// Asks the provider to spend more effort before answering.
    var thinksDeeper = false
}

/// Add another vendor by conforming to this protocol and listing it in `ProviderCatalog`.
protocol AIProvider: Sendable {
    var id: String { get }
    var name: String { get }
    var keyPageURL: URL { get }
    /// Shown next to the key field, so that people know where their text goes before they send any.
    var dataNotice: String { get }
    var defaultModels: [AIModel] { get }

    func models(apiKey: String) async throws -> [AIModel]
    /// Yields text fragments in order. Throws `AIError`.
    func stream(_ request: AIRequest, apiKey: String) -> AsyncThrowingStream<String, Error>
}

enum AIError: Error, Equatable, Sendable {
    case missingKey
    case invalidKey
    case permissionDenied(String)
    case outOfCredit
    case rateLimited(retryAfter: Int?)
    case modelUnavailable(String)
    case badRequest(String)
    case blocked
    case interrupted
    case emptyResponse
    case offline
    case timedOut
    case server(Int)
    case unknown(String)

    var message: String {
        switch self {
        case .missingKey: "還沒有設定 API Key。"
        case .invalidKey: "API Key 無效，請重新貼上。"
        case .permissionDenied(let detail): Self.join("這把 API Key 沒有使用權限。", detail)
        case .outOfCredit: "帳戶的預付額度已用完，請到 AI Studio 儲值。"
        case .rateLimited(let seconds?): "已達使用上限，請在 \(seconds) 秒後再試，或換一個模型。"
        case .rateLimited(nil): "已達使用上限，請稍後再試，或換一個模型。"
        case .modelUnavailable(let model): "無法使用模型 \(model)，請在設定中換一個。"
        case .badRequest(let detail): Self.join("供應商不接受這次請求。", detail)
        case .blocked: "內容被供應商的安全機制擋下。"
        case .interrupted: "回應中斷，目前的內容可能不完整。"
        case .emptyResponse: "模型沒有回傳內容，請再試一次。"
        case .offline: "目前沒有網路連線。"
        case .timedOut: "等候逾時，請再試一次。"
        case .server(let code): "供應商暫時無法服務（\(code)），請稍後再試。"
        case .unknown(let detail): Self.join("發生未預期的錯誤。", detail)
        }
    }

    var needsSettings: Bool {
        switch self {
        case .missingKey, .invalidKey, .permissionDenied, .modelUnavailable: true
        default: false
        }
    }

    private static func join(_ message: String, _ detail: String) -> String {
        detail.isEmpty ? message : "\(message)\n\(detail)"
    }
}
