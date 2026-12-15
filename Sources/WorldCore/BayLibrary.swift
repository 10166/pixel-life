import Foundation

/// A named, frozen world is just another SaveStore. The first one keeps the
/// original paths. No name typed by a player ever becomes a filesystem path.
public struct BaySummary: Codable, Sendable, Equatable, Identifiable {
    public let id: Int
    public let name: String
    public let era: Era
    public let title: String
    public let epoch: Int
    public let day: Int
    public let population: Int
    public let seed: UInt64
    public let legend: Int
    public let route: Route
    public let homeland: Homeland?

    public init(id: Int, name: String, world: World) {
        self.id = id
        self.name = name
        era = world.era
        title = world.title
        epoch = world.epoch
        day = world.day
        population = world.people.count
        seed = world.seed
        legend = world.localLegend
        route = world.route
        homeland = world.homeland
    }
}

public struct BayIndex: Codable, Sendable, Equatable {
    fileprivate let version: Int
    public fileprivate(set) var active: Int
    public fileprivate(set) var items: [BaySummary]
    public init() { version = 1; active = 0; items = [] }
    public var activeName: String { items.first { $0.id == active }?.name ?? "初到苇湾" }
    public var others: [BaySummary] { items.filter { $0.id != active } }
    public func current(_ world: World) -> BaySummary {
        BaySummary(id:active,name:activeName,world:world)
    }
    fileprivate var valid: Bool {
        guard version == 1 else { return false }
        if items.isEmpty { return active == 0 }
        var prior = -1
        for item in items {
            guard item.id > prior && item.id < 1_000_000_000, item.epoch > 0 && item.day > 0,
                  !item.name.isEmpty && item.name.count <= 24, (0...48).contains(item.population),
                  Legend.book.indices.contains(item.legend), item.legend > 0 else { return false }
            prior = item.id
        }
        return items.first?.id == 0 && items.contains { $0.id == active }
    }
}

public enum BayDestination: Sendable {
    case resume(Int)
    case fork(name: String)
    case fresh(name: String, seed: UInt64, homeland: Homeland? = nil)
}

public enum BayIssue: Error, LocalizedError {
    case invalid, changed, missing, pending, duplicate, reserved
    public var errorDescription: String? {
        switch self {
        case .invalid: "河湾目录不完整。原有进度仍保留在存档文件夹中。"
        case .changed: "存档目录已变化，请重新打开应用。"
        case .missing: "这份进度没有读入，当前世界已保留。"
        case .pending: "请等陨星落地后再切换。"
        case .duplicate: "这个名字已经用过了，请换一个存档名。"
        case .reserved: "请选择另一份进度。"
        }
    }
}

public struct BayLibrary: Sendable {
    public let folder: URL
    public init(folder: URL) { self.folder = folder }
    public var manifest: URL { folder.appendingPathComponent("worlds.plist") }
    public func store(_ id: Int) -> SaveStore {
        let path = folder.appendingPathComponent("Worlds",isDirectory:true)
            .appendingPathComponent(String(id),isDirectory:true)
        return SaveStore(folder:id == 0 ? folder : path)
    }

    public func read() throws -> BayIndex {
        guard FileManager.default.fileExists(atPath:manifest.path) else { return BayIndex() }
        let index = try PropertyListDecoder().decode(BayIndex.self,from:Data(contentsOf:manifest))
        guard index.valid else { throw BayIssue.invalid }
        return index
    }

    private func write(_ index: BayIndex) throws {
        guard index.valid else { throw BayIssue.invalid }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        try encoder.encode(index).write(to:manifest,options:.atomic)
    }

    /// Called on the single writer queue while its process holds the root
    /// lease. A crash before the atomic manifest swap reopens the old bay.
    /// A crash after it finds a fully written and validated destination.
    public func switchTo(_ destination: BayDestination, index: BayIndex, current: GameFile,
                         now: Date = Date()) throws -> (BayIndex,GameFile) {
        guard current.pendingImpact == nil else { throw BayIssue.pending }
        guard index == (try read()) else { throw BayIssue.changed }
        var updated = index
        let previous = index.current(current.world)
        if let row = updated.items.firstIndex(where:{ $0.id == index.active }) { updated.items[row] = previous }
        else { updated.items.append(previous) }
        let targetID: Int
        let name: String
        var next: GameFile
        switch destination {
        case .resume(let id):
            guard id != index.active, let other = index.items.first(where: { $0.id == id }) else {
                throw BayIssue.reserved
            }
            guard var frozen = try store(id).restore(), frozen.world.seed == other.seed else {
                throw BayIssue.missing
            }
            targetID = id
            name = other.name
            // An inactive world is frozen even if the active one develops offline.
            // The Mac follows the user's desktop and privacy choices. Each bay
            // owns its clock and its hazard policy, including an automatic rate.
            let simulation = frozen.preferences
            _ = frozen.resume(at:frozen.savedAt)
            frozen.preferences = current.preferences
            frozen.preferences.pause = simulation.pause
            frozen.preferences.pace = simulation.pace
            frozen.preferences.crisisRate = simulation.crisisRate
            next = frozen
        case .fork(let title), .fresh(let title,_,_):
            var id = (updated.items.last?.id ?? 0)+1
            // A previous interrupted creation may have left a complete directory.
            // Never reuse it for an unrelated world.
            while FileManager.default.fileExists(atPath:store(id).folder.path) { id += 1 }
            guard id < 1_000_000_000 else { throw BayIssue.invalid }
            targetID = id
            let trimmed = title.trimmingCharacters(in:.whitespacesAndNewlines)
                .components(separatedBy:.newlines).joined(separator:" ")
            let label = trimmed.isEmpty ? "苇湾 \(id+1)" : trimmed
            name = String(label.prefix(24))
            guard !updated.items.contains(where:{ $0.name == name }) else { throw BayIssue.duplicate }
            if case .fresh(_,let seed,let homeland) = destination {
                next = GameFile(world:World(seed:seed,homeland:homeland),preferences:current.preferences,
                                timetable:Timetable(hour:current.timetable.animatedHour),date:now)
            } else {
                next = current
            }
        }
        next.savedAt = max(now,next.savedAt)
        next.preferences.firstRun = false
        let target = store(targetID)
        let summary = BaySummary(id:targetID,name:name,world:next.world)
        if let row = updated.items.firstIndex(where:{ $0.id == targetID }) { updated.items[row] = summary }
        else { updated.items.append(summary) }
        updated.active = targetID
        try store(index.active).write(current)
        try target.write(next)
        guard try target.read(.current) == next else { throw BayIssue.missing }
        try write(updated)
        return (updated,next)
    }
}
