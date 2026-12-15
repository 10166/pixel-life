import Foundation

/// Six materials and eleven local traditions. The bell's copper fragment
/// belongs to both the first age and the first story.
public enum Keepsake: Int, Sendable, Identifiable, Codable, CaseIterable {
    case copper, granaryJar, masonry, axle, bridge, pad
    case mooring, blueThread, gate, lantern, vane, shade, tracks, clouds, song, chart, sign

    public var id: Self { self }
    public var origin: Era? { Era(rawValue:rawValue) }
    public var tale: Legend? {
        if self == .copper { return Legend.book[0] }
        if rawValue < Era.allCases.count { return nil }
        return Legend.book[rawValue-Era.allCases.count+1]
    }

    public var name: String {
        if let tale { return tale.keepsake }
        return ["缺口铜片","刻痕粮罐","断砖","旧轮轴","折断的桥墩","空发射基座"][rawValue]
    }

    public var trace: String {
        if let tale { return tale.legacy }
        switch self {
        case .granaryJar: return "陶片上有七道短线。孩子们对着夕阳数了两次，学会给一周的口粮做记号。"
        case .masonry: return "两块残砖严丝合缝地扣在一起。泥瓦匠把这个形状记在了掌心。"
        case .axle: return "铁轴上有两圈擦得发亮的凹槽。木匠照着那道弧，刨出了第一只轮毂。"
        case .bridge: return "河心的断面上留着几根铁筋。每逢枯水，渡船都在原来的桥影里靠岸。"
        case .pad: return "石台上的四个螺孔朝着同一片天空。夜里，孩子们躺在台上等一颗会走的星。"
        default: return ""
        }
    }

    static func item(era: Era, legend: Int) -> Self {
        guard Legend.book.indices.contains(legend) else { return .copper }
        let index = legend > 0 ? Era.allCases.count + legend - 1 : era.rawValue
        return Self(rawValue:index) ?? .copper
    }
}

extension Relic {
    public var item: Keepsake { .item(era:era,legend:story ?? 0) }
}

/// A provenance record is small and independent of the 32 visual snapshots.
/// Only the most recent find of a given kind is kept. The live map still has
/// one physical relic no matter how many civilizations have passed.
public struct Find: Sendable, Equatable, Codable, Identifiable {
    public let relic: Relic
    public let place: String
    public let event: Int
    public var id: Keepsake { relic.item }
}

extension World {
    /// Earlier saves can supply a real find through the last surviving relic,
    /// but never get credit for an object only seen in the storybook.
    public var collection: [Find] {
        if let finds { return finds }
        guard let relic, relic.epoch < epoch,
              let record = journal.last(where: { $0.kind == .discovery && $0.epoch == relic.epoch+1 &&
                  $0.title.contains(relic.name) }) else { return [] }
        return [Find(relic:relic,place:name(at:record),event:record.id)]
    }

    public func find(_ item: Keepsake) -> Find? { collection.first { $0.id == item } }

    mutating func remember(_ relic: Relic, event: Int) {
        var contents = collection.filter { $0.id != relic.item }
        contents.append(Find(relic:relic,place:tiles[relic.tile].name,event:event))
        finds = contents
    }

    public func chapter(of item: Keepsake) -> Entry? {
        guard let origin = find(item)?.relic, let tale = item.tale else { return nil }
        return journal.last { $0.epoch == origin.epoch && $0.story == tale.id }
    }
}
