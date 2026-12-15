import Foundation

public struct GameFile: Codable, Sendable, Equatable {
    public static let version = 1
    public let version: Int
    public var world: World
    public var preferences: Preferences
    public var timetable: Timetable
    public var savedAt: Date
    public var pendingImpact: Cast?
    public var savedLaunch: Bool
    public init(world: World, preferences: Preferences = Preferences(), timetable: Timetable = Timetable(),
                date: Date = Date(), pendingImpact: Cast? = nil, savedLaunch: Bool = false) {
        self.version = Self.version
        self.world = world
        self.preferences = preferences
        self.timetable = timetable
        self.savedAt = date
        self.pendingImpact = pendingImpact
        self.savedLaunch = savedLaunch
    }

    public mutating func resume(at now: Date) -> Int {
        var count = 0
        if let cast = pendingImpact {
            world.perform(cast)
            pendingImpact = nil
        }
        if preferences.offline && !preferences.pause {
            count = world.offline(seconds:now.timeIntervalSince(savedAt))
        }
        savedAt = max(now,savedAt)
        return count
    }
}

public enum SaveFailure: Error, LocalizedError {
    case invalid
    case unsupported(Int)
    public var errorDescription: String? {
        switch self {
        case .invalid: "存档缺少必要的数据"
        case .unsupported(let version): "这是更新版本的存档 v\(version)，请使用对应的应用打开"
        }
    }
}

/// One serial writer owns a store. Writes are atomic. Only a validated current
/// file may displace the last good backup. A third slot is reserved for rollback.
public struct SaveStore: Sendable {
    public enum Slot: String, Sendable {
        case current = "bay.plist", backup = "previous.plist", beforeImpact = "before-impact.plist"
    }
    public let folder: URL
    public init(folder: URL) { self.folder = folder }
    public func url(_ slot: Slot) -> URL { folder.appendingPathComponent(slot.rawValue) }
    public func exists(_ slot: Slot) -> Bool { FileManager.default.fileExists(atPath:url(slot).path) }

    public func read(_ slot: Slot) throws -> GameFile {
        try Self.decode(Data(contentsOf:url(slot)))
    }
    public func restore() throws -> GameFile? {
        guard exists(.current) || exists(.backup) else { return nil }
        do { return try read(.current) }
        catch SaveFailure.unsupported(let v) { throw SaveFailure.unsupported(v) }
        catch { return try read(.backup) }
    }

    private static func checkVersion(_ data: Data) throws {
        struct Header: Decodable { let version: Int }
        let v = try PropertyListDecoder().decode(Header.self,from:data).version
        guard v == GameFile.version else { throw SaveFailure.unsupported(v) }
    }

    public static func decode(_ data: Data) throws -> GameFile {
        try checkVersion(data)
        var game = try PropertyListDecoder().decode(GameFile.self, from:data)
        guard game.valid else { throw SaveFailure.invalid }
        game.preferences.sanitize()
        return game
    }

    /// A rollback keeps current controls, permission preferences and the wall
    /// clock watermark. Do not publish the restored simulation before this
    /// returns. Failure leaves the old live world and its file untouched.
    public func rollback(from live: GameFile) throws -> GameFile {
        let point = try read(.beforeImpact)
        guard live.pendingImpact == nil, point.pendingImpact == nil, point.world.disaster == nil,
              point.world.seed == live.world.seed else { throw SaveFailure.invalid }
        var result = live
        result.world = point.world
        result.timetable = point.timetable
        result.savedLaunch = point.savedLaunch
        result.savedAt = max(point.savedAt,live.savedAt)
        try write(result)
        return result
    }

    private func checkDestination(_ slot: Slot) throws {
        guard exists(slot) else { return }
        let bytes = try Data(contentsOf:url(slot))
        do { try Self.checkVersion(bytes) }
        catch is DecodingError { /* A malformed old slot may be replaced. */ }
    }

    public func write(_ game: GameFile, as slot: Slot = .current) throws {
        guard game.valid else { throw SaveFailure.invalid }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(game)
        try FileManager.default.createDirectory(at:folder, withIntermediateDirectories:true)
        if slot != .current { try checkDestination(slot) }
        if slot == .current && exists(.current) {
            let old = try Data(contentsOf:url(.current))
            do {
                _ = try Self.decode(old)
                try checkDestination(.backup)
                try old.write(to:url(.backup), options:.atomic)
            } catch SaveFailure.unsupported(let v) {
                throw SaveFailure.unsupported(v)
            } catch is DecodingError {
                // Leave previous.plist intact if a damaged file is being repaired.
            } catch SaveFailure.invalid { }
        }
        try data.write(to:url(slot), options:.atomic)
    }
}
