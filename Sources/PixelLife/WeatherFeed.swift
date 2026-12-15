import Foundation
import WorldCore

struct Town: Identifiable {
    let id: String
    let latitude: Double
    let longitude: Double
    init(_ name: String, _ lat: Double, _ lon: Double) {
        id = name; latitude = lat; longitude = lon
    }
    static let list = [
        Town("上海",31.23,121.47),Town("北京",39.90,116.40),Town("广州",23.13,113.26),
        Town("深圳",22.54,114.06),Town("成都",30.57,104.07),Town("杭州",30.27,120.16),
        Town("南京",32.06,118.80),Town("武汉",30.59,114.31),Town("重庆",29.56,106.55),
        Town("西安",34.34,108.94),Town("香港",22.32,114.17),Town("台北",25.03,121.57),
        Town("东京",35.68,139.69),Town("新加坡",1.35,103.82),Town("悉尼",-33.87,151.21),
        Town("伦敦",51.51,-0.13),Town("巴黎",48.86,2.35),Town("纽约",40.71,-74.01),
        Town("旧金山",37.77,-122.42),Town("温哥华",49.28,-123.12)
    ]
}

struct CityObservation: Decodable, Sendable {
    struct Current: Decodable, Sendable {
        var weather_code: Int
        var wind_speed_10m: Double
    }
    struct Solar: Decodable, Sendable {
        var sunrise: [Double?]
        var sunset: [Double?]
    }
    var current: Current
    var daily: Solar?
    var utc_offset_seconds: Int

    var weather: Weather {
        switch current.weather_code {
        case 45,48: .mist
        case 71...77,85,86: .snow
        case 51...67,80...82: .rain
        case 95...99: .storm
        default: current.wind_speed_10m > 22 ? .wind : .clear
        }
    }
    func solarHour(at date: Date) -> Double? {
        guard let rising = daily?.sunrise.first ?? nil, let setting = daily?.sunset.first ?? nil,
              setting > rising else { return nil }
        func local(_ unix: Double) -> Double {
            Light.wrap((unix + Double(utc_offset_seconds))/86400) * 24
        }
        return Timetable.solar(hour:local(date.timeIntervalSince1970),sunrise:local(rising),sunset:local(setting))
    }
}

@MainActor
final class WeatherFeed {
    typealias Fetch = @Sendable (URLRequest) async throws -> Data
    let town: Town
    private let fetch: Fetch
    private let clock: () -> Date
    private var request: Task<Void,Never>?
    private var serial: UInt64 = 0
    private var next = Date.distantPast
    private var fetched: Date?
    private var reading: CityObservation?
    private(set) var status = "正在同步…"
    private(set) var failed = false

    init(town: Town, clock: @escaping () -> Date = Date.init, fetch: Fetch? = nil) {
        self.town = town
        self.clock = clock
        self.fetch = fetch ?? { request in
            let config = URLSessionConfiguration.ephemeral
            config.httpShouldSetCookies = false
            config.urlCache = nil
            let session = URLSession(configuration:config)
            defer { session.finishTasksAndInvalidate() }
            let (data,response) = try await session.data(for:request)
            guard (response as? HTTPURLResponse)?.statusCode == 200,
                  data.count <= 1_048_576 else { throw URLError(.badServerResponse) }
            return data
        }
    }
    var latest: CityObservation? {
        guard let fetched, (0..<7200).contains(clock().timeIntervalSince(fetched)) else { return nil }
        return reading
    }
    func stop() {
        serial &+= 1
        request?.cancel()
        request = nil
    }

    @discardableResult
    func refreshIfNeeded() -> Task<Void,Never>? {
        let now = clock()
        if failed && latest == nil { status = "连接中断，已切回模拟" }
        if next.timeIntervalSince(now) > 1201 { next = .distantPast }
        guard now >= next && request == nil else { return nil }
        next = now.addingTimeInterval(1200)
        let endpoint = "https://api.open-meteo.com/v1/forecast?latitude=\(town.latitude)&longitude=\(town.longitude)" +
            "&current=weather_code,wind_speed_10m&daily=sunrise,sunset&timezone=auto&timeformat=unixtime&forecast_days=1"
        guard let url = URL(string:endpoint) else { return nil }
        let token = serial
        let load = fetch
        request = Task { [weak self] in
            defer { if self?.serial == token { self?.request = nil } }
            do {
                let data = try await load(URLRequest(url:url,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:9))
                let result = try JSONDecoder().decode(CityObservation.self,from:data)
                guard (0...99).contains(result.current.weather_code),
                      (0...500).contains(result.current.wind_speed_10m),
                      (-43_200...50_400).contains(result.utc_offset_seconds) else {
                    throw URLError(.cannotParseResponse)
                }
                guard !Task.isCancelled, let self, self.serial == token else { return }
                reading = result
                let timestamp = clock()
                fetched = timestamp
                failed = false
                status = town.id + " · " + result.weather.rawValue + "　" +
                         timestamp.formatted(date:.omitted,time:.shortened) + " 更新"
            } catch {
                guard !Task.isCancelled, let self, self.serial == token else { return }
                failed = true
                if let date = fetched, latest != nil {
                    status = "同步失败，上次更新 " + date.formatted(date:.omitted,time:.shortened)
                } else {
                    status = "连接中断，已切回模拟"
                }
            }
        }
        return request
    }
}

extension Host {
    func refreshEnvironment() {
        environment?.stop()
        environment = nil
        sensorSolar = nil
        sensorWeather = nil
        if prefs.weatherMode == .city || prefs.clock == .solar,
           let town = Town.list.first(where: { $0.id == prefs.city }) {
            environment = WeatherFeed(town:town)
            environment?.refreshIfNeeded()
        }
    }
}
