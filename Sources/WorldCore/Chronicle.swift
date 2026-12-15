import Foundation

public struct Legend: Identifiable, Sendable {
    public let id: Int
    public let title, origin: String
    public let chapters: [String]
    public let fork, legacy: String

    public func text(in era: Era, changed: Bool) -> String {
        changed ? Self.branches[id][era.rawValue] : chapters[era.rawValue]
    }
}

public enum EventKind: String, Codable, Sendable, CaseIterable {
    case origin, route, settlement, era, research, rescue, story, weather, miracle, tradition
    case impact, extinction, rebirth, launch, signal, discovery, festival, crisis
    public var symbol: String {
        switch self {
        case .origin, .rebirth: "leaf"
        case .route, .settlement: "signpost.right"
        case .era: "building.2"
        case .research: "lightbulb"
        case .rescue: "lifepreserver"
        case .crisis: "exclamationmark.triangle"
        case .story: "book"
        case .weather: "cloud.sun"
        case .miracle: "wand.and.stars"
        case .tradition, .festival: "bell"
        case .impact, .extinction: "sparkle"
        case .launch, .signal, .discovery: "sparkles"
        }
    }
    public var important: Bool {
        switch self {
        case .origin, .era, .crisis, .extinction, .rebirth, .launch, .discovery, .story, .tradition, .signal, .route: true
        default: false
        }
    }
}

public struct Entry: Identifiable, Codable, Equatable, Sendable {
    public let id, epoch, day, tick, tile: Int
    public let era: Era
    public let kind: EventKind
    public let title, text: String
    public let story: Int?
    public let cause: Int?
    public let frameID: Int?
    public let weather: Weather
    public let changed: Bool?
    public let cast: Cast?
    public let ceremony: Ceremony?
    public let project: Technology?
    public let route: Route?
    public let placeName: String?
    public let inOrbit: Bool?
    public let placeCustom: Custom?
    public let meeting: Meeting?
    public let song: UInt8?
    public let homeland: Homeland?
    public let calamity: Calamity?
    public let consequence: Consequence?
    /// Retain the small rescue log even if its full keyframe is evicted.
    public let radio: LastLight?

    var naming: Custom? {
        if let placeCustom { return placeCustom }
        // Older v1 journals used the same kind for a naming and a family event.
        guard kind == .tradition, title.hasPrefix("人们把这里叫作") else { return nil }
        return Custom.allCases.first(where:{ title.contains($0.rawValue) })
    }
}

/// Memories store only what the camera needs. They contain no command queue,
/// RNG mutations, network clients, timers, or recursive event history.
public struct Memory: Codable, Equatable, Sendable, Identifiable {
    public let id, tick, epoch, dawn: Int
    public let seed: UInt64
    public let era: Era
    public let route: Route
    public let weather: Weather
    public let tiles: [Tile]
    public let people: [Resident]
    public let flock: [Sheep]
    public let satellites: [Int]
    public let hasLaunched: Bool
    public let relic: Relic?
    public let localLegend: Int
    public let alternateBell: Bool
    // Optional additions keep the earliest v1 snapshots readable.
    public let dog: Sheepdog?
    public let alternateLegend: Bool?
    public let firstSignalWind: Bool?
    public let ribbon: Bool?
    public let economy: Economy?
    public let food: Int?
    public let disaster: Disaster?
    public let homeland: Homeland?

    init(id: Int, world: World) {
        self.id = id
        tick = world.tick
        epoch = world.epoch
        dawn = world.dawn
        seed = world.seed
        era = world.era
        route = world.route
        weather = world.weather
        tiles = world.tiles
        people = world.people
        flock = world.flock
        dog = world.dog
        satellites = world.satellites
        hasLaunched = world.hasLaunched
        relic = world.relic
        localLegend = world.localLegend
        alternateBell = world.alternateBell
        alternateLegend = world.alternateLegend
        firstSignalWind = world.firstSignalWind
        ribbon = world.ribbon
        economy = world.economy
        food = world.food
        disaster = world.disaster
        homeland = world.homeland
    }

    public func scene() -> World {
        var w = World(seed: seed)
        w.tick = tick
        w.epoch = epoch
        w.fixedHomeland = homeland
        w.dawn = dawn
        w.era = era
        w.route = route
        w.weather = weather
        w.tiles = tiles
        w.people = people
        w.flock = flock
        w.dog = dog
        if dog == nil && disaster == nil { w.callDog() }
        w.satellites = satellites
        w.hasLaunched = hasLaunched
        w.relic = relic
        w.localLegend = localLegend
        w.alternateBell = alternateBell
        w.alternateLegend = alternateLegend ?? false
        w.firstSignalWind = firstSignalWind
        w.ribbon = ribbon ?? false
        if let economy { w.economy = economy }
        if let food { w.food = food }
        w.disaster = disaster
        w.journal = []
        w.memories = []
        return w
    }
}

extension World {
    @discardableResult
    mutating func record(_ kind: EventKind, _ title: String, _ text: String, at tile: Int,
                         story: Int? = nil, cause: Int? = nil, capture: Bool = false,
                         changed: Bool? = nil, cast: Cast? = nil, ceremony: Ceremony? = nil,
                         project: Technology? = nil, placeCustom: Custom? = nil, meeting: Meeting? = nil,
                         song: UInt8? = nil, calamity: Calamity? = nil, consequence: Consequence? = nil) -> Int {
        nextID += 1
        if capture {
            memories.append(Memory(id: nextID, world: self))
            if memories.count > 32 {
                // Repeated casting may displace another small moment, never all
                // the history of an era or the start of the previous generation.
                let protected = Set(journal.lazy.filter { entry in
                    [.origin,.rebirth,.era,.extinction,.launch,.story].contains(entry.kind)
                }.compactMap(\.frameID))
                // A long succession of epochs eventually fills all 32 slots
                // with landmarks. Reserve the newest eight for recent activity
                // so the next action cannot immediately erase the previous one.
                // Keep one actual witness to each of the three long arcs.
                // Thirteen bookmarks at most. All the other slots still rotate.
                var witnesses = Set<Int>()
                func keep(_ entry: Entry?) {
                    if let entry,entry.frameID == entry.id { witnesses.insert(entry.id) }
                }
                keep(journal.first { $0.kind == .origin })
                keep(journal.first { $0.ceremony == .ribbon })
                keep(journal.last { $0.ceremony == .ribbon && $0.kind == .festival })
                keep(journal.last { $0.kind == .route })
                keep(journal.last { $0.project == .conductors })
                keep(journal.first { $0.ceremony == .grid && $0.era >= .electric })
                keep(journal.first { $0.kind == .launch })
                keep(journal.last { $0.kind == .extinction })
                let recent = journal.last { $0.kind == .crisis && $0.consequence != nil }
                keep(recent)
                if let cause = recent?.cause { keep(journal.last { $0.id == cause }) }
                keep(journal.last { $0.kind == .rebirth })
                keep(journal.first { $0.ceremony == .firstStar })
                keep(journal.first { $0.kind == .signal })
                keep(journal.first { $0.meeting == .star })
                keep(journal.last { $0.song != nil })
                let pool = memories.dropLast(8)
                let remove = pool.firstIndex { !protected.contains($0.id) && !witnesses.contains($0.id) }
                    ?? pool.firstIndex { !witnesses.contains($0.id) }
                memories.remove(at:remove ?? 0)
            }
        }
        let frame = memories.last { $0.era == era && $0.epoch == epoch &&
            ($0.homeland ?? Homeland.chosen(seed:seed,epoch:epoch)) == homeland }
        journal.append(Entry(id: nextID, epoch: epoch, day: day, tick: tick, tile: tile,
                             era: era, kind: kind, title: title, text: text, story: story, cause: cause,
                             frameID: frame?.id, weather: weather, changed:changed, cast:cast, ceremony:ceremony,
                             project:project,route:route,placeName:tiles[tile].name,inOrbit:hasLaunched,
                             placeCustom:placeCustom,meeting:meeting,song:song,homeland:homeland,
                             calamity:calamity,consequence:consequence,radio:listening))
        if journal.count > 512 { pruneJournal() }
        return nextID
    }

    /// Preserve an uninterrupted recent history even after hundreds of major
    /// events. Keep the name and the three original casts of each living custom
    /// together. At most 24 × 4 such records can be pinned.
    private mutating func pruneJournal() {
        var pinned = Set<Int>()
        if let song = journal.last(where:{ $0.song != nil }) { pinned.insert(song.id) }
        var named = Set<Int>()
        var pairs = Set<Meeting>()
        var causes = [Int:Int]()
        for entry in journal.reversed() {
            if let pair = entry.meeting, pairs.insert(pair).inserted {
                pinned.insert(entry.id)
                if let event = entry.cause { pinned.insert(event) }
            }
            if entry.kind == .tradition, !named.contains(entry.tile),
               let custom = tiles[entry.tile].custom,
               entry.naming == custom {
                named.insert(entry.tile)
                pinned.insert(entry.id)
                if let key = entry.cause { causes[key] = 3 }
            }
            if let depth = causes.removeValue(forKey:entry.id) {
                pinned.insert(entry.id)
                if depth > 1, let key = entry.cause { causes[key] = depth-1 }
            }
        }
        if let stall = economy.market {
            pinned.insert(stall.rain)
            if let event = stall.opening { pinned.insert(event) }
        }
        if let origin = journal.last(where: { $0.kind == .route && $0.epoch == epoch }) {
            pinned.insert(origin.id)
            if let rain = origin.cause { pinned.insert(rain) }
        }
        // Keep the short chains of evidence available under journal pressure.
        // Up to eight entries per act, including the ordinary rain or lightning
        // strike that began it. Keyframes retain their separate 32-frame cap.
        for act in RiverAct.allCases {
            for page in RiverStory(act,in:self).pages {
                pinned.insert(page.id)
                if let cause = page.entry.cause { pinned.insert(cause) }
            }
        }
        // Preserve the first star's origin throughout later epochs.
        if let first = journal.first(where: { $0.kind == .launch }) { pinned.insert(first.id) }
        if let latest = journal.last(where:{ $0.kind == .crisis && $0.consequence != nil }) {
            pinned.insert(latest.id)
            if let cause = latest.cause { pinned.insert(cause) }
        }
        if let warning = crisis?.cause { pinned.insert(warning) }
        let older = journal.dropLast(96)
        let victim = older.firstIndex { !$0.kind.important && !pinned.contains($0.id) }
            ?? older.firstIndex { !pinned.contains($0.id) }
            ?? 0
        journal.remove(at:victim)
    }

    public func captured(_ entry: Entry) -> Bool {
        memories.contains { frame in
            frame.id == entry.frameID && frame.tick == entry.tick && frame.epoch == entry.epoch && frame.era == entry.era
        }
    }

    public func name(at entry: Entry) -> String {
        if let old = entry.placeName { return old }
        if let scene = memories.first(where: { $0.id == entry.frameID }) { return scene.tiles[entry.tile].name }
        return tiles[entry.tile].name
    }

    public func recalling(_ entry: Entry) -> World {
        if let frame = memories.first(where: { $0.id == entry.frameID }) {
            var value = frame.scene()
            if let oldStyle = entry.homeland { value.fixedHomeland = oldStyle }
            value.lastLight = entry.radio
            if entry.radio != nil { value.nextID = entry.id }
            value.weather = entry.weather
            value.tick = entry.tick
            value.dawn = max(0, entry.tick - (entry.day - 1) * Self.ticksPerDay)
            if let name = entry.placeName, name != value.tiles[entry.tile].name {
                value.tiles[entry.tile].memory = name
            }
            return value
        }
        // Old entries can outlive their exact keyframe. Reconstruct a diorama of
        // the correct time, with no machinery from the current era.
        var w = World.showcase(entry.era, seed:seed, route:entry.route == .pasture ? .pasture : .fields)
        w.lastLight = entry.radio
        if entry.radio != nil { w.nextID = max(w.nextID,entry.id) }
        w.weather = entry.weather
        w.epoch = entry.epoch
        w.fixedHomeland = entry.homeland
        w.tick = entry.tick
        w.dawn = max(0, w.tick - (entry.day - 1) * Self.ticksPerDay)
        let launched = entry.inOrbit ?? (entry.kind == .launch || (entry.era == .orbital && entry.story == 0))
        w.hasLaunched = launched
        w.satellites = satellites.filter { $0 < entry.epoch || ($0 == entry.epoch && launched) }
        if !w.satellites.isEmpty { w.firstSignalWind = firstSignalWind }
        if entry.epoch > 1,entry.era == .camp {
            // Old archives can retain the landfall but not its photograph.
            // The opening camp was at the ford. Subsequent generations may
            // have pitched their tents anywhere the grass first recovered.
            let landed = journal.first { $0.epoch == entry.epoch && $0.kind == .rebirth }?.tile
            if let site = landed ?? (entry.ceremony == .firstStar ? entry.tile : nil),
               site >= 0,site+1 < w.tiles.count {
                let delta = Self.center(site)-Self.center(w.economy.campTile)
                w.economy.campTile = site
                for index in w.tiles.indices { w.tiles[index].site = nil }
                w.tiles[site].site = .home
                w.tiles[site+1].site = .landmark
                func shift(_ x:Double) -> Double { min(0.997,max(0.003,x+delta)) }
                for id in w.people.indices {
                    w.people[id].home = site
                    w.people[id].x = shift(w.people[id].x)
                    w.people[id].target = shift(w.people[id].target)
                }
                for id in w.flock.indices {
                    w.flock[id].x = shift(w.flock[id].x)
                    w.flock[id].target = shift(w.flock[id].target)
                }
                w.callDog()
                if entry.ceremony == .firstStar,let id = w.people.firstIndex(where:\.child) {
                    w.people[id].job = .observe
                    let marker = min(0.995,Self.center(site)+0.032)
                    w.people[id].x = marker
                    w.people[id].target = marker
                }
            }
        }
        if let name = entry.placeName, name != w.tiles[entry.tile].name { w.tiles[entry.tile].memory = name }
        if entry.kind == .discovery, let find = collection.first(where: { $0.event == entry.id }) {
            w.relic = find.relic
        }
        if entry.ceremony == .grid && !w.economy.protected {
            w.economy.known.append(.conductors)
            // A power-grid event implies that a working conductor existed
            // even when the exact photograph has already rotated out.
            if let named = journal.last(where:{ $0.id <= entry.id && $0.epoch == entry.epoch && $0.naming == .light }) {
                w.tiles[named.tile].memory = Custom.light.rawValue
            }
        }
        if entry.kind == .research, let craft = entry.project {
            for item in craft.prerequisites + [craft] where !w.economy.known.contains(item) {
                w.economy.known.append(item)
            }
            w.chooseProject()
        }
        return w
    }

    mutating func tellTales(cause: Int) {
        let close = era == .orbital && !hasLaunched
        for story in [0, localLegend] {
            if close && story == 0 { continue }
            if journal.contains(where:{ $0.epoch == epoch && $0.story == story && $0.era == era }) { continue }
            if hasLaunched && era == .orbital && story != 0 { continue }
            let legend = Legend.book[story]
            let changed = story == 0 ? alternateBell : alternateLegend
            let place = legend.location(in:self,changed:changed)
            record(.story, legend.title + " · " + era.title(for:route),
                   legend.text(in: era, changed: changed), at: place, story: story, cause: cause, changed:changed)
        }
    }
}
