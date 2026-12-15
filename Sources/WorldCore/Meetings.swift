import Foundation

/// A meeting is a single scene from two tales, not another six-chapter
/// biography. Conditions depend only on the world and recorded interventions.
public enum Meeting: String, Codable, Identifiable, CaseIterable, Sendable {
    case school, ferry, bread, star

    public var id: Self { self }
    public var title: String { manuscript.0 }
    public var text: String { manuscript.1 }
    public var stories: (Int,Int) {
        switch self {
        case .school: (2,11)
        case .ferry: (1,4)
        case .bread: (7,8)
        case .star: (10,0)
        }
    }
    public var tile: Int {
        switch self { case .school: 9; case .ferry,.bread: World.fordTile; case .star: 20 }
    }
    public var hour: Double {
        switch self { case .school: 20.5; case .ferry: 21; case .bread: 16.4; case .star: 22.2 }
    }
    public var era: Era {
        switch self { case .school,.star: .electric; case .ferry: .kingdom; case .bread: .village }
    }
    public var weather: Weather {
        switch self { case .school,.star: .clear; case .ferry: .rain; case .bread: .snow }
    }
    public var hint: String {
        switch self {
        case .school: "电气时代以后，给十号地一片庇护，让鸟儿借着萤火过河。"
        case .ferry: "城楼建成后，给渡口下一场雨。留意最后一班船。"
        case .bread: "聚落建成后，在雪天给九号地施生长术。开了互市，也可以等雪自己来。"
        case .star: "让卫星留在天上。下一纪的人学会天文观测后，会再读一次它的信号。"
        }
    }
    public var visitTile: Int { self == .bread ? 8 : tile }

    public func words(wind: Bool) -> String {
        if self == .star && wind {
            return "观星台解出了旧卫星里的风声。城里年纪最大的人摊开手掌，说起小时候从磨坊门前跑过，风里有一颗铜铃。"
        }
        return text
    }
}

extension World {
    public func encounter(_ key: Meeting) -> Entry? {
        journal.last { $0.meeting == key }
    }

    private mutating func meet(_ key: Meeting, cause: Int?) {
        guard disaster == nil, era >= key.era, encounter(key)?.epoch != epoch else { return }
        let wind = key == .star && firstSignalWind == true
        record(.story,key.title,key.words(wind:wind),at:key.tile,cause:cause,capture:true,changed:wind,meeting:key)
    }

    mutating func meetingAfter(_ cast: Cast, event: Int) {
        switch cast.spell {
        case .shield where cast.range.contains(Meeting.school.tile):
            meet(.school,cause:event)
        case .rain where cast.range.contains(World.fordTile):
            meet(.ferry,cause:event)
        case .grow where weather == .snow && cast.range.contains(Meeting.bread.visitTile):
            meet(.bread,cause:event)
        default: break
        }
    }

    /// A story local to this river can also invite a visiting one. A player
    /// on another seed can deliberately arrange the same encounter.
    mutating func meetingToday() {
        guard era >= .village && disaster == nil else { return }
        let event: Meeting
        if weather == .snow && (economy.market?.open == true || [7,8].contains(localLegend)) {
            event = .bread
        } else if era >= .kingdom && weather == .rain && [1,4].contains(localLegend) {
            event = .ferry
        } else if era >= .electric && season == 2 && weather == .clear && [2,11].contains(localLegend) {
            event = .school
        } else { return }
        guard encounter(event)?.epoch != epoch else { return }
        let origin = event == .bread ? economy.market?.opening : nil
        let local = localLegend
        let chapter = journal.last { $0.epoch == epoch && $0.story == local }
        meet(event,cause:origin ?? chapter?.id)
    }

    mutating func decodeOldSignal() {
        guard satellites.contains(where:{ $0 < epoch }) else { return }
        let signal = journal.last { $0.epoch == epoch && $0.kind == .signal }
        meet(.star,cause:signal?.id ?? discovery(of:.astronomy)?.id)
    }
}
