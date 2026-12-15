import Foundation

extension World {
    public static let stationTile = 14
    public static let launchTile = 21
    public static let fordTile = 6
    public static func center(_ id: Int) -> Double { (Double(id) + 0.5) / 24 }

    /// A fixture is a separate value, never a command to mutate the live game.
    public static func showcase(_ era: Era, seed: UInt64 = 1206, route: Route = .fields, population: Int? = nil, homeland: Homeland? = nil) -> Self {
        var world = World(seed:seed,homeland:homeland)
        world.route = era == .camp ? .undecided : route
        world.era = era
        world.weather = .clear
        world.simulatedWeather = .clear
        world.economy.known = Technology.allCases.filter { $0.era < era && $0 != .conductors }
        world.economy.cityState = era > .village
        world.chooseProject()
        let places = min(48, max(6, population ?? [6, 12, 18, 25, 32, 36][era.rawValue]))
        // Spread demonstration residents along the roads and away from the
        // tops of the bridge piers. Fixtures use the same names as live play.
        for id in 6..<places {
            let home = [10, 11, 12, 13, 15][id % 5]
            world.addResident(near:home)
            let section = (id-6)*43 % (places-6)
            let x = (1.7 + 19.5 * (Double(section)+0.42) / Double(places-6))/24
            world.people[id].x = x
            world.people[id].target = x + (id.isMultiple(of:2) ? 0.019 : -0.03)
            world.people[id].facingRight = id.isMultiple(of:2)
        }
        world.economy.beds = places + 2
        world.food = places * 5
        world.buildDistricts()
        world.journal = []
        world.memories = []
        let event = world.record(.era, era.title, "苇湾的一个瞬间。", at: 14, capture: true)
        world.tellTales(cause: event)
        return world
    }

    mutating func buildDistricts() {
        for i in tiles.indices { tiles[i].site = nil }
        let map: [Int: Purpose]
        switch era {
        case .camp:
            map = [7: .home, 8: .landmark]
        case .village:
            economy.campTile = 11
            map = [5: .dock, 8: .farm, 10: .home, 11: .home, 12: .landmark,
                   14: .exchange, 17: .industry]
        case .kingdom:
            map = [5: .dock, 8: .farm, 10: .home, 11: .home, 12: .exchange,
                   13: .home, 14: .landmark, 15: .home, 17: .industry, 20: .lookout]
        case .steam, .electric, .orbital:
            map = [5: .dock, 8: .farm, 10: .home, 11: .home, 12: .exchange,
                   13: .home, 14: .landmark, 15: .home, 17: .industry,
                   18: .industry, 20: .lookout, 21: .dock]
        }
        for (id, purpose) in map { tiles[id].site = purpose }
    }
}
