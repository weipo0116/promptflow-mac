import Foundation
import Observation

struct HistoryItem: Codable, Equatable, Identifiable, Sendable {
    var id = UUID()
    var date = Date()
    var original: String
    var enhanced: String
    var mode: EnhanceMode
}

/// The latest results, kept in one local file that only the current user can read.
@MainActor @Observable
final class HistoryStore {
    static let limit = 20

    private(set) var items: [HistoryItem] = []
    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL), let saved = try? JSONDecoder().decode([HistoryItem].self, from: data) {
            items = Array(saved.prefix(Self.limit))
        }
    }

    func add(_ item: HistoryItem) {
        items.removeAll { $0.original == item.original && $0.enhanced == item.enhanced }
        items.insert(item, at: 0)
        items = Array(items.prefix(Self.limit))
        save()
    }

    /// Keeps a hand-edited result in step with its entry.
    func update(_ id: HistoryItem.ID, enhanced: String) {
        guard let index = items.firstIndex(where: { $0.id == id }), items[index].enhanced != enhanced else { return }
        items[index].enhanced = enhanced
        save()
    }

    func clear() {
        items = []
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func save() {
        let manager = FileManager.default
        do {
            try manager.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(items).write(to: fileURL, options: .atomic)
            try manager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: fileURL.path)
        } catch {
            NSLog("Prompt Enhancer could not save its history: \(error.localizedDescription)")
        }
    }
}
