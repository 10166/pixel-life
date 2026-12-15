import WorldCore

/// Only the last painted facade of each plot (plus its mirrored neighbour)
/// survives. A change in local light, snow pattern, era, style or animation
/// phase invalidates that one facade. No world, view or session is retained.
struct HouseCache {
    struct Key: Equatable {
        let item: Structure
        let region: Homeland
        let style, phase, snow: Int
        let light: Sunlight
    }
    struct Entry {
        let key: Key
        let art: Raster
    }
    private var plots: [Entry?] = []

    mutating func draw(_ item: Structure, plot: Int, at x: Int, style: Int, phase: Int,
                       light: Sunlight, region: Homeland, mirror: Bool = false, in dest: inout Raster) {
        if plots.isEmpty { plots = Array(repeating:nil,count:48) }
        let i = plot+(mirror ? 24 : 0)
        let pose: Int
        switch item {
        case .hide,.jetty,.waterTank,.coalQuay: pose = 0
        case .stonePier: pose = region == .setouchi ? phase : 0
        default: pose = phase
        }
        // All buildings occupy 72×35 source pixels and start at y=5.
        // Align the eight-column snowfall pattern to the actual plot.
        let shift = light.cold ? ((x-36) & 7) : 0
        let key = Key(item:item,region:region,style:style,phase:pose,snow:shift,light:light)
        if plots[i]?.key != key {
            let raw = item.sprite(variant:style,phase:pose,homeland:region)
            var art = Raster(width:80,height:35)
            art.place(raw,36+shift,0,light,flip:mirror,snow:item != .hearth)
            plots[i] = Entry(key:key,art:art)
        }
        if let entry = plots[i] { dest.placeFacade(entry.art,left:x-36-shift) }
    }
}
