import Foundation

enum ProviderCatalog {
    /// One provider for now. A second one only needs an `AIProvider` type and a picker in Settings.
    static let current: any AIProvider = GeminiProvider()
}

struct GeminiProvider: AIProvider {
    let id = "gemini"
    let name = "Gemini"
    let keyPageURL = URL(string: "https://aistudio.google.com/apikey")!
    let dataNotice = """
        按下 Enter 後，你輸入的文字會直接傳到 Google Gemini，不經過其他伺服器。\
        使用免費額度時，Google 可能用這些內容改進產品並由人工檢視，請勿輸入機密或個人資料。
        """
    let defaultModels = [
        AIModel(id: "gemini-3.8-flash", name: "Gemini 3.8 Flash"),
        AIModel(id: "gemini-3.5-flash-lite", name: "Gemini 3.5 Flash-Lite"),
        AIModel(id: "gemini-4-argon", name: "Gemini 4 Argon"),
    ]

    private let session: URLSession

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            // Ephemeral: prompts and results never reach a disk cache.
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 60
            self.session = URLSession(configuration: configuration)
        }
    }

    func models(apiKey: String) async throws -> [AIModel] {
        var found: [AIModel] = []
        var pageToken: String?
        repeat {
            var query = [URLQueryItem(name: "pageSize", value: "1000")]
            if let pageToken { query.append(URLQueryItem(name: "pageToken", value: pageToken)) }
            let url = GeminiWire.baseURL.appending(path: "models").appending(queryItems: query)
            do {
                let (data, response) = try await session.data(for: request(url, apiKey: apiKey))
                let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard status == 200 else { throw GeminiWire.error(status: status, data: data, model: "") }
                let page = try JSONDecoder().decode(GeminiWire.ModelPage.self, from: data)
                found += GeminiWire.textModels(from: page.models ?? [])
                pageToken = page.nextPageToken
            } catch {
                throw Self.describe(error)
            }
        } while pageToken?.isEmpty == false
        return found
    }

    func stream(_ request: AIRequest, apiKey: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    var urlRequest = self.request(GeminiWire.baseURL.appending(path: "interactions"), apiKey: apiKey)
                    urlRequest.httpMethod = "POST"
                    urlRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
                    urlRequest.httpBody = try GeminiWire.body(for: request)

                    let (bytes, response) = try await session.bytes(for: urlRequest)
                    let status = (response as? HTTPURLResponse)?.statusCode ?? 0
                    guard status == 200 else {
                        var body = Data()
                        for try await byte in bytes.prefix(65_536) { body.append(byte) }
                        throw GeminiWire.error(status: status, data: body, model: request.model)
                    }

                    var isCompleted = false
                    for try await line in bytes.lines {
                        switch try GeminiWire.event(fromLine: line, model: request.model) {
                        case .text(let text): continuation.yield(text)
                        case .completed: isCompleted = true
                        case .ignored: break
                        }
                    }
                    continuation.finish(throwing: isCompleted ? nil : AIError.interrupted)
                } catch {
                    continuation.finish(throwing: Self.describe(error))
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    /// The key travels in a header, never in the address, so it cannot end up in logs.
    private func request(_ url: URL, apiKey: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        return request
    }

    private static func describe(_ error: Error) -> AIError {
        if let error = error as? AIError { return error }
        guard let error = error as? URLError else { return .unknown(error.localizedDescription) }
        switch error.code {
        case .notConnectedToInternet, .dataNotAllowed, .cannotFindHost, .dnsLookupFailed: return .offline
        case .timedOut: return .timedOut
        case .networkConnectionLost: return .interrupted
        default: return .unknown(error.localizedDescription)
        }
    }
}
