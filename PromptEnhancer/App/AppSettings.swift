import Foundation
import Observation

@MainActor @Observable
final class AppSettings {
    var mode: EnhanceMode { didSet { defaults.set(mode.rawValue, forKey: "mode") } }
    var modelID: String { didSet { defaults.set(modelID, forKey: "modelID") } }
    var models: [AIModel] { didSet { save(models, "models") } }
    var shortcut: Shortcut { didSet { save(shortcut, "shortcut") } }
    var hidesWhenInactive: Bool { didSet { defaults.set(hidesWhenInactive, forKey: "hidesWhenInactive") } }
    /// Off until the user asks for it.
    var bringsInSelection: Bool { didSet { defaults.set(bringsInSelection, forKey: "bringsInSelection") } }

    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard, provider: any AIProvider) {
        func load<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
            defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
        }
        self.defaults = defaults
        let models = load([AIModel].self, "models") ?? provider.defaultModels
        self.models = models
        mode = defaults.string(forKey: "mode").flatMap(EnhanceMode.init) ?? .auto
        modelID = defaults.string(forKey: "modelID") ?? provider.defaultModels[0].id
        shortcut = load(Shortcut.self, "shortcut") ?? .default
        hidesWhenInactive = defaults.object(forKey: "hidesWhenInactive") as? Bool ?? true
        bringsInSelection = defaults.bool(forKey: "bringsInSelection")
    }

    private func save(_ value: some Encodable, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
