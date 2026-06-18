import Foundation

/// JSON-codable persistence into the shared App Group `UserDefaults`.
///
/// We store everything in the App Group suite (not `.standard`) so the widgets
/// and Live Activity can read the same values. This is the native analogue of
/// the web app's `use-remote-storage` hook. See `docs/01-architecture.md`.
enum Persisted {
    static func save<T: Encodable>(_ value: T, key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        AppGroup.defaults.set(data, forKey: key)
    }

    static func load<T: Decodable>(_ type: T.Type, key: String, default fallback: T) -> T {
        guard let data = AppGroup.defaults.data(forKey: key),
              let value = try? JSONDecoder().decode(T.self, from: data)
        else { return fallback }
        return value
    }
}
