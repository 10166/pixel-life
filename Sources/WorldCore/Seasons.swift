import Foundation

/// Events can trigger a small scene both now and when revisiting the chronicle.
/// All decisions about whether a custom occurs belong to the fixed-step world.
public enum Ceremony: String, Sendable, Equatable, Codable {
    case ribbon, grid, forecast, firstStar, reception, custom, homecoming
}

public struct Forecast: Sendable, Equatable, Codable {
    public let day: Int
    public let weather: Weather
    public var description: String {
        switch weather {
        case .clear: "会放晴。"
        case .wind: "会起风。"
        case .rain: "有雨，记得收麦子。"
        case .snow: "会落雪，羊圈已铺上干草。"
        case .storm: "有雷雨，渔船正在回港。"
        case .mist: "会起雾，渡口已点灯。"
        }
    }
}

extension World {
    public var season: Int { (day-1)/24%4 }
    public var year: Int { (day-1)/96 }

    private mutating func pickWeather(on day: Int) -> Weather {
        let winter = (day-1)/24%4 == 3
        return switch dice.pick(100) {
        case 0..<43: .clear
        case 43..<59: .wind
        case 59..<81: winter ? .snow : .rain
        case 81..<90: .mist
        case 90..<94: .storm
        default: winter ? .snow : .clear
        }
    }

    mutating func changeWeather(override weatherOverride: Weather?) {
        if weatherUntilDay <= day {
            // Consume an announced observation once, including after a relaunch.
            if let due = prediction, due.day == day {
                simulatedWeather = due.weather
            } else {
                simulatedWeather = pickWeather(on:day)
            }
            prediction = nil
            weatherUntilDay = day + 1 + dice.pick(3)
        }
        weather = weatherOverride ?? simulatedWeather
        guard disaster == nil else { return }
        if hasLaunched && weatherOverride == nil && weatherUntilDay == day + 1 && prediction == nil {
            let next = Forecast(day:day+1,weather:pickWeather(on:day+1))
            prediction = next
            let seasonNumber = (day-1)/24
            if economy.forecastSeason != seasonNumber && next.weather != weather &&
               (next.weather.isWet || next.weather == .snow || economy.forecastSeason == nil) {
                economy.forecastSeason = seasonNumber
                let launch = journal.last { $0.kind == .launch && $0.epoch == epoch }?.id
                record(.weather,"卫星的来信","明天，河湾" + next.description,
                       at:21,cause:launch,capture:true,ceremony:.forecast)
            }
        }
        if weatherOverride != nil { prediction = nil }
        if weather.isWet && season == 0 && ribbon && economy.springObserved != year {
            celebrateSpring()
        }
        if era >= .electric && weather == .storm && economy.protected && economy.gridSeason != (day-1)/24 {
            economy.gridSeason = (day-1)/24
            let learned = discovery(of:.conductors)?.id
            record(.weather,"整条街亮了起来","雷光落在" + tiles[conductorTile].name +
                   "的塔尖。守夜人看见旧城的灯，从西边一路亮到海岸。",at:conductorTile,
                   cause:learned,capture:true,ceremony:.grid)
        }
    }

    mutating func celebrateSpring() {
        guard disaster == nil && economy.springObserved != year else { return }
        economy.springObserved = year
        let name = people.first(where: \.child)?.name ?? "小牧人"
        let key = record(.festival,"老树上的红布",name + "在开春第一场雨后，给老树系上新布条。听说第一片红布，来自牧人给羊挡雨的头巾。",
                         at:3,cause:economy.ribbonCause,capture:true,ceremony:.ribbon)
        if economy.ribbonCause == nil { economy.ribbonCause = key }
        callChildrenToTree()
    }

    mutating func callChildrenToTree() {
        for i in people.indices where people[i].child {
            people[i].job = .play
            people[i].target = Self.center(3) + 0.004
            people[i].lockUntil = tick + 130
            people[i].lastEvent = "给老树的枝头系上红布。"
        }
    }
}
