import PixelArt
import WorldCore

/// One motif can be pending. Changing generation, entering the lab or loading a
/// snapshot cancels it immediately, without scheduling a background audio timer.
struct Chime {
    let era: Era
    let epoch: Int
    let when: Double
    let contact: Bool
    var sounded = false
}

@MainActor
extension Host {
    func resetCues() {
        spellEchoes.removeAll()
        bell = nil
        occasion = nil
        crisisBegan = nil
        input.calamity = nil
        passingMeeting = nil
        input.meeting = nil
        streetMusic = StreetMusic()
        input.music = nil
        audio.stopEffects()
    }

    func recentCustom(since before: Int) {
        guard before != world.nextID, world.disaster == nil else { return }
        for event in world.journal.reversed() {
            if event.id <= before { break }
            if let pair = event.meeting {
                let delay = event.cause.flatMap { n in world.journal.last { $0.id == n }?.cast } == nil ? 0.0 : 1.65
                passingMeeting = (pair,timetable.seconds+delay,event.changed == true)
            }
            if event.kind == .signal { scheduleBell(delay:2.05,contact:true) }
            guard let ceremony = event.ceremony else { continue }
            if ceremony == .ribbon || ceremony == .forecast || ceremony == .reception || ceremony == .custom || ceremony == .homecoming || ceremony == .firstStar {
                let delay = event.kind == .tradition ? 1.45 : (event.cast == nil ? 0.0 : 2.0)
                occasion = (ceremony,timetable.seconds+delay,event.tile)
            }
            if ceremony == .grid && event.cast == nil {
                leaveEcho(Cast(.bolt,tile:event.tile),contained:true)
            }
            break
        }
    }

    func scheduleBell(delay: Double, contact: Bool = false) {
        guard world.disaster == nil else { return }
        bell = Chime(era:world.era,epoch:world.epoch,when:timetable.seconds+delay,contact:contact)
    }

    func nextBell(time: Double) -> BellPulse? {
        guard var cue = bell else { return nil }
        let age = time - cue.when
        guard cue.era == world.era, cue.epoch == world.epoch, world.disaster == nil, age < 2.2 else {
            bell = nil
            return nil
        }
        guard age >= 0 else { return nil }
        if !cue.sounded {
            if prefs.sound && !prefs.quiet && (duet?.finished ?? true) && (presenting || panelVisible) {
                let oldVoice = cue.contact && !world.hasLaunched && world.epoch > 1
                audio.chime(cue.contact ? .orbital : cue.era,
                            alternative:oldVoice ? world.firstSignalWind == true : world.alternateBell)
            }
            cue.sounded = true
            bell = cue
        }
        let x = switch cue.era {
        case .camp: cue.contact ? World.center(world.economy.campTile) : presentation.flock.first ?? World.center(3)
        case .village: World.center(world.alternateBell ? 17 : 12)
        case .kingdom: World.center(12)
        case .steam, .electric: World.center(cue.contact ? World.launchTile : World.stationTile)
        case .orbital: World.center(cue.contact ? World.launchTile : World.stationTile)
        }
        return BellPulse(at:x,age:age,orbital:cue.contact)
    }

    func leaveEcho(_ cast: Cast, contained: Bool) {
        if cast.spell == .wind { spellEchoes.removeAll { $0.cast.spell == .wind } }
        if cast.spell == .bolt { spellEchoes.removeAll { $0.cast.spell == .bolt } }
        if cast.spell == .rain {
            spellEchoes.removeAll { $0.cast.spell == .rain && $0.cast.range == cast.range }
        }
        spellEchoes.append(SpellEcho(cast,at:timetable.seconds,conducted:world.economy.protected,contained:contained))
        if spellEchoes.count > 8 { spellEchoes.removeFirst(spellEchoes.count-8) }
    }
}
