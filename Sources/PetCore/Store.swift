import Foundation

/// Each dog's whole life in one versioned JSON file in Application Support. Writes are atomic.
/// A save this build can't read is never overwritten: it's moved aside first, or (if that fails, or the save comes
/// from a newer build) the dog is left read-only for this run and nothing is written over it.
public enum Store {
    public struct Saved<S: Codable & Sendable>: Codable, Sendable { public var savedAt: Date; public var state: S }
    private struct Peek: Codable { struct S: Codable { var version: Int? }; var state: S }

    /// LC_SAVES=<folder> keeps everything there instead (testing: your own pets are never touched).
    static let testDir = ProcessInfo.processInfo.environment["LC_SAVES"].map { URL(fileURLWithPath: $0) }
    nonisolated(unsafe) public internal(set) static var dir = testDir ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("LittleCompanion")
    /// Each dog keeps its own life; Ollie keeps the original file so older saves carry on.
    static func url(_ dog: String) -> URL { dir.appendingPathComponent(dog == "ollie" ? "state.json" : "state-\(dog).json") }

    /// Dogs whose save must not be written this run (saved by a newer build, couldn't be opened, or unreadable and couldn't be moved aside).
    nonisolated(unsafe) public static var readOnly: Set<String> = []

    /// A dog's save (most callers and the tests).
    public static func load(_ dog: String) -> Saved<DogState>? { load(dog, as: DogState.self) }

    /// A pet's save, read as its species' state (each species' file has the layout its state type writes).
    public static func load<S: Codable & Sendable>(_ dog: String, as: S.Type) -> Saved<S>? {
        let url = url(dog)
        readOnly.remove(dog)
        guard let data = try? Data(contentsOf: url) else {
            if FileManager.default.fileExists(atPath: url.path) { readOnly.insert(dog); NSLog("LittleCompanion: could not open \(dog)'s save; leaving it untouched") }
            return nil
        }
        if let v = (try? JSONDecoder().decode(Peek.self, from: data))?.state.version, v > DogState.currentVersion {
            NSLog("LittleCompanion: \(dog)'s save is from a newer version (\(v)); leaving it untouched")
            readOnly.insert(dog)
            return nil
        }
        do {
            return try JSONDecoder().decode(Saved<S>.self, from: data)
        } catch {
            // Never overwrite an unreadable dog: keep the file aside before a new one is adopted.
            let aside = url.deletingLastPathComponent().appendingPathComponent("state-\(dog).unreadable-\(Int(Date().timeIntervalSince1970)).json")
            do { try FileManager.default.moveItem(at: url, to: aside) }
            catch { readOnly.insert(dog); NSLog("LittleCompanion: could not move \(dog)'s unreadable save aside (\(error)); not saving over it") ; return nil }
            NSLog("LittleCompanion: could not read \(dog)'s save (\(error)); kept it at \(aside.path)")
            return nil
        }
    }

    public static func save<S: Codable & Sendable>(_ state: S, dog: String) {
        guard !readOnly.contains(dog) else { return }
        let url = url(dog)
        do {
            if !FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path) {   // asking is much cheaper on Windows
                try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            }
            try JSONEncoder().encode(Saved(savedAt: Date(), state: state)).write(to: url, options: .atomic)
        } catch {
            NSLog("LittleCompanion: save failed: \(error)")
        }
    }

    // MARK: - Which pets you've had, and what you call them

    public struct Friend: Codable, Sendable, Equatable {
        public var name: String?   // yours; nil: its usual one
        public var met: Date?      // when you brought it home; nil: before anyone wrote it down
        public init(name: String? = nil, met: Date? = nil) { self.name = name; self.met = met }
    }
    static var friendsURL: URL { dir.appendingPathComponent("friends.json") }
    /// By pet; only those you've brought home from the garden or renamed (see `had`).
    nonisolated(unsafe) public private(set) static var friends: [String: Friend] = loadFriends()
    /// The file couldn't be read, nor moved aside: names last for this run only.
    nonisolated(unsafe) private static var friendsReadOnly = false

    static func loadFriends() -> [String: Friend] {
        friendsReadOnly = false
        guard let data = try? Data(contentsOf: friendsURL) else {
            friendsReadOnly = FileManager.default.fileExists(atPath: friendsURL.path); return [:]
        }
        if let f = try? JSONDecoder().decode([String: Friend].self, from: data) { return f }
        let aside = dir.appendingPathComponent("friends.unreadable-\(Int(Date().timeIntervalSince1970)).json")
        do { try FileManager.default.moveItem(at: friendsURL, to: aside); NSLog("LittleCompanion: could not read the pets' names; kept them at \(aside.path)") }
        catch { friendsReadOnly = true; NSLog("LittleCompanion: could not read the pets' names or move them aside (\(error)); not saving over them") }
        return [:]
    }
    static func reloadFriends() { friends = loadFriends() }

    /// Writes down what you call a pet (nil: its usual name) and, the first time you bring it home, the date you met.
    public static func befriend(_ pet: String, name: String?, met: Date? = nil) {
        friends[pet] = Friend(name: name, met: friends[pet]?.met ?? met)
        guard !friendsReadOnly else { return }
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            try JSONEncoder().encode(friends).write(to: friendsURL, options: .atomic)
        } catch { NSLog("LittleCompanion: saving the pets' names failed: \(error)") }
    }
    /// Whether you've had this pet before: it has a saved life, or you've brought it home.
    public static func had(_ pet: String) -> Bool { friends[pet] != nil || FileManager.default.fileExists(atPath: url(pet).path) }

    /// The pet on the desktop, remembered between launches; nil before the first one.
    public static var current: String? {
        get { testDir != nil ? try? String(contentsOf: dir.appendingPathComponent("current"), encoding: .utf8) : UserDefaults.standard.string(forKey: "dog") }
        set {
            if testDir != nil {
                try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                try? newValue?.write(to: dir.appendingPathComponent("current"), atomically: true, encoding: .utf8)
                return
            }
            UserDefaults.standard.set(newValue, forKey: "dog")
            UserDefaults.standard.synchronize()   // Windows doesn't write it to disk by itself
        }
    }
}
