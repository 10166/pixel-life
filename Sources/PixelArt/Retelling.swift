import Foundation
import WorldCore

/// A self-contained, seekable illustration. The same pose, train timetable,
/// weather and trajectory are used by the inspector and the film writer.
/// Only the private ruin miniature is advanced. The source is read-only.
public struct Retelling: Sendable {
    public let base: World
    public let center: Double
    public let hour: Double
    private let entry: Entry?
    private let activePair: Meeting?
    private let story: Int?
    private let fork: Bool
    private let event: Bool
    private var previewAftermath: World?

    public init(_ recorded: Entry, in archive: World, width: Int) {
        entry = recorded
        activePair = recorded.meeting
        story = recorded.story
        fork = recorded.changed == true
        event = true
        let viewed = archive.recalling(recorded)
        base = viewed
        if recorded.kind == .extinction {
            previewAftermath = viewed.aftermath(of:recorded)
        }
        var aim = recorded.radio.map { LastLight.bank($0.position()) } ?? World.center(recorded.tile)
        if recorded.ceremony == .ribbon { aim = World.center(3) }
        if recorded.ceremony == .firstStar { aim = min(1,aim+0.032+7/Double(max(320,width))) }
        if recorded.ceremony == .grid {
            aim = LightningAnchor(viewed,width:max(320,width),tile:recorded.tile).fraction
        }
        center = aim
        let night = recorded.song != nil || recorded.kind == .extinction || recorded.kind == .discovery || recorded.kind == .launch || recorded.kind == .signal || recorded.ceremony == .grid
        let fair = (recorded.ceremony == .custom && viewed.tiles[recorded.tile].custom?.night == true) ||
            (recorded.ceremony == .homecoming && viewed.homeland.evening)
        let local = recorded.meeting?.hour ?? recorded.story.map { Legend.book[$0].localHour } ?? ((night || fair) ? 21 : 13)
        hour = Light(hour:local - 12 + 24*aim).hour
    }

    public init(illustration: World, center: Double, hour: Double, entry: Entry?,
                legend: Int? = nil, changed: Bool = false, meeting: Meeting? = nil) {
        base = illustration
        self.center = center
        self.hour = hour
        self.entry = entry
        activePair = meeting
        story = meeting == nil ? legend : nil
        fork = changed
        event = false
    }

    public mutating func frame(at seconds: Double, in archive: World, width: Int,
                               reduced: Bool = false, sun: Bool = true, moon: Bool = true) -> (World,SceneInput) {
        var viewed = base
        let x = center
        let second = seconds.isFinite ? min(1e10,max(0,seconds)) : 0
        var local = SceneInput(time:second,light:Light(hour:hour))
        local.closeUp = true
        local.reduced = reduced
        local.showSun = sun
        local.showMoon = moon
        local.weather = viewed.weather
        local.trainTime = local.time
        if let story = viewed.listening {
            local.showSun = false
            local.showMoon = false
            local.weather = story.ending == nil ? .rain : .clear
            if !reduced && (story.phase == .incoming || story.phase == .escort || story.phase == .dawn) {
                // Replay a short walk entirely inside the same crop. Treat
                // the end of the clip as a hold, never a live game command.
                let top = story.phase == .incoming ? LastLight.ringTicks-1 :
                    (story.phase == .dawn ? 190 : min(22,19_000/max(320,width)))
                let step = min(Double(top),second*5)
                for _ in 0..<Int(step) { viewed.stepRadio() }
                local.radioFraction = step-Double(Int(step))
            }
            return (viewed,local)
        }
        if let activePair {
            let phase = local.time.truncatingRemainder(dividingBy:MeetingFrame.duration)
            local.meeting = MeetingFrame(activePair,age:phase,wind:entry?.changed == true)
            local.weather = activePair.weather
        }
        if let story {
            local.vignette = Vignette(story,world:viewed,time:local.time,changed:fork,preview:true)
            if story == 0 || story == 9 {
                let arrival: Double = story == 0 && viewed.era == .village ? 1.02 : 0
                local.bell = BellPulse(at:x,age:local.time.truncatingRemainder(dividingBy:5.5)-arrival,
                                       orbital:viewed.era == .orbital)
            }
        }
        if event, let entry {
            if let song = entry.song {
                local.valleySong(viewed,at:local.time.truncatingRemainder(dividingBy:8),replies:song)
            } else {
                local.witness = Witness(entry,world:viewed,time:local.time,reduced:reduced)
            }
            let hasRibbon = entry.ceremony == .ribbon
            let t = local.time.truncatingRemainder(dividingBy:hasRibbon ? 11 : 8)
            if let cast = entry.cast {
                local.spells = [SpellEcho(cast,at:local.time-t,conducted:viewed.economy.protected,contained:true)]
            } else if entry.ceremony == .grid {
                local.spells = [SpellEcho(Cast(.bolt,tile:entry.tile),at:local.time-t,conducted:true,contained:true)]
            }
            if let ceremony = entry.ceremony {
                local.ceremony = CeremonyFrame(ceremony,age:t - (hasRibbon && entry.cast != nil ? 2 : 0),tile:entry.tile)
            }
        }
        if let rail = Rail(era:viewed.era) {
            let span = Double(max(320,width))
            // Keep the station in view through a real deceleration, dwell
            // and departure, including on ultrawide desktops.
            let phase = (local.time+2.1).truncatingRemainder(dividingBy:12)
            if abs(x-World.center(World.stationTile)) < 0.045 {
                let elapsed = phase - 3.5
                local.trainTime = rail.stationArrival + elapsed
                let travel = elapsed < 0 ? -min(1,-elapsed/3.5) : min(1,max(0,(elapsed-rail.dwell)/3.9))
                local.vehicle = x + travel*abs(travel)*230/span
            } else {
                local.vehicle = rail.journey(at:local.time+rail.stationArrival).center
            }
        }
        if !reduced && (entry?.kind == .launch || (story == 0 && viewed.era == .orbital)) && local.time < 5.6 {
            local.launch = true
            local.playback = .launch(local.time)
            local.bell = nil
            local.showSun = false
            local.showMoon = false
        }
        if event, let entry, entry.kind == .extinction, var ashes = previewAftermath {
            // Advance just the saved miniature. Stop before the next generation
            // unless its real snapshot already exists in the historical record.
            local.showSun = false
            local.showMoon = false
            let elapsed = max(0,local.time-1.2)
            let target = reduced ? 125 : Int(min(599,elapsed*11+max(0,elapsed-4)*57))
            if target < (ashes.disaster?.age ?? 0) {
                ashes = viewed.aftermath(of:entry)
            }
            if let age = ashes.disaster?.age, age < target {
                for _ in age..<target { ashes.step(override:entry.weather) }
            }
            previewAftermath = ashes
            if local.time >= 1.2 || reduced { viewed = ashes }
            if target == 599,
               let rebirth = archive.journal.first(where: { $0.kind == .rebirth && $0.cause == entry.id }),
               let frame = archive.memories.first(where: { $0.id == rebirth.frameID }) {
                viewed = frame.scene()
            }
            if !reduced && entry.calamity == nil { local.playback = .impact(local.time,entry.tile) }
        }
        if event, let entry, let cause = entry.calamity {
            let prevented = entry.kind == .rescue
            let warning = entry.kind == .crisis && entry.consequence == nil
            let incoming = entry.kind == .extinction && local.time<1.2 && !reduced
            if entry.kind != .extinction || local.time < 5.8 {
                local.calamity = CalamityFrame(cause,tile:entry.tile,
                    state:prevented ? .sheltered : (warning || incoming ? .warning : .strike),
                    age:reduced ? 2 : max(0,local.time-(entry.kind == .extinction ? 1.2 : 0)))
            }
            if entry.kind == .crisis, entry.consequence == .retreat || entry.consequence == .collapse,
               let prior = archive.journal.last(where:{ $0.id == entry.cause && $0.kind == .crisis }) {
                local.renewal = Renewal(from:archive.recalling(prior),departure:2.2,elapsed:local.time)
            }
        }
        return (viewed,local)
    }
}
