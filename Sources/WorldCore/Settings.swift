import Foundation

public enum SkyClock: String, Codable, Sendable, CaseIterable {
    case desktop = "本机时间", accelerated = "8 分钟一昼夜", demo = "2 分钟一昼夜", still = "固定时刻", solar = "城市日出日落"
}

public enum WeatherMode: String, Codable, Sendable, CaseIterable {
    case simulation = "本地模拟", fixed = "固定天气", city = "城市天气"
}

public enum SpectaclePolicy: String, Codable, Sendable, CaseIterable {
    case allow = "允许越界", manual = "仅手动施法", contained = "只在地面"
}

public struct Preferences: Codable, Sendable, Equatable {
    public var band = 20
    public var width = 1.0
    /// Nil keeps existing saves following the Dock without a schema migration.
    public var screenWidth: Bool?
    public var opacity = 1.0
    public var emphasizeEdges: Bool?
    public var baseline = 0.0
    public var displayID: UInt32?
    public var pause = false
    public var pace = Pace.normal
    public var crisisRate: CrisisRate?
    public var crises: CrisisRate { crisisRate ?? (pace == .tour ? .peaceful : .usual) }
    private var paceRevision: Int? = 1
    public var clock = SkyClock.accelerated
    public var fixedHour = 12.0
    public private(set) var previousCycle: SkyClock?
    public var sun = true
    public var moon = true
    public var weatherMode = WeatherMode.simulation
    public var forcedWeather = Weather.clear
    public var city = "上海"
    public var effects = SpectaclePolicy.allow
    public var quiet = false
    public var hidden = false
    public var desktopOnly = false
    public var energyAware = true
    public var sound = false
    public var offline = false
    public var senseLoad = false
    public var senseWindows = false
    public var continuous = false
    public var hotKey = 0
    public var firstRun = true
    public init() {}

    public mutating func preview(hour: Double) {
        guard hour.isFinite else { return }
        if clock != .still { previousCycle = clock }
        clock = .still
        fixedHour = min(24,max(0,hour))
    }

    public mutating func continueCycle() {
        guard clock == .still else { return }
        clock = previousCycle.flatMap { $0 == .still ? nil : $0 } ?? .accelerated
        previousCycle = nil
    }

    public mutating func sanitize() {
        // Version 1.0 started every world in accelerated showcase mode.
        // Change that default once, then respect a deliberate tour selection.
        if paceRevision == nil {
            if pace == .tour { pace = .normal }
            paceRevision = 1
        }
        if ![20,28,36].contains(band) { band = 20 }
        width = min(1,max(0.25,width))
        baseline = min(240,max(-10,baseline))
        opacity = min(1,max(0.2,opacity))
        fixedHour = min(24,max(0,fixedHour))
        hotKey = min(3,max(0,hotKey))
    }
}

public struct Timetable: Codable, Sendable, Equatable {
    public var animatedHour: Double
    public var seconds: Double = 0
    public var trainSeconds: Double = 0

    public init(hour: Double = 10) { animatedHour = hour }
    public mutating func advance(_ delta: Double, clock: SkyClock, moveTrain: Bool = true) {
        seconds += delta
        if moveTrain { trainSeconds += delta }
        switch clock {
        case .accelerated: animatedHour = Light(hour:animatedHour + delta / 20).hour
        case .demo: animatedHour = Light(hour:animatedHour + delta / 5).hour
        default: break
        }
    }

    public func light(_ prefs: Preferences, desktopHour: Double, solarHour: Double? = nil) -> Light {
        switch prefs.clock {
        case .desktop: Light(hour:desktopHour)
        case .solar: Light(hour:solarHour ?? desktopHour)
        case .still: Light(hour:prefs.fixedHour)
        default: Light(hour:animatedHour)
        }
    }

    public static func solar(hour: Double, sunrise: Double, sunset: Double) -> Double? {
        guard sunrise >= 0 && sunrise < sunset && sunset < 24 else { return nil }
        if (sunrise...sunset).contains(hour) {
            return 6 + (hour-sunrise)*12/(sunset-sunrise)
        }
        let elapsed = (hour < sunrise ? hour+24 : hour)-sunset
        return Light(hour:18 + elapsed*12/(24-sunset+sunrise)).hour
    }
}
