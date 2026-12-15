import Foundation

// Codable accepts out-of-domain numbers, including invalid indices and non-finite
// floating point coordinates. Reject those before rendering a saved scene or playing
// back its history. Limits for monotonically increasing counters leave arithmetic slack.
private let counter = 0...1_000_000_000_000
private let tileIDs = 0..<24

private extension Cast {
    var valid: Bool {
        tileIDs.contains(start) && tileIDs.contains(end) && held.isFinite && held >= 0
    }
}

private extension Economy {
    var valid: Bool {
        guard (1...64).contains(beds), (0...48).contains(workers), tileIDs.contains(campTile),
              campTile < 23, known.count <= Technology.allCases.count,
              Set(known).count == known.count, hazardIDs.count <= 3,
              (relearning?.count ?? 0) <= Technology.allCases.count,
              (relearning?.allSatisfy { !known.contains($0) } ?? true),
              (relearning.map { Set($0).count == $0.count } ?? true),
              hazardIDs.allSatisfy(counter.contains), counter.contains(latestRain ?? 0),
              counter.contains(launchedAtDay ?? 0), counter.contains(ribbonCause ?? 0),
              counter.contains(springObserved ?? 0), counter.contains(gridSeason ?? 0),
              counter.contains(forecastSeason ?? 0), (1...7).contains(chorus ?? 1), market?.valid ?? true else { return false }
        return [wood, daysFed, harvests, migrations, shortDays, idleDays, farmVotes, flockVotes,
                research, yield, strikeCount].allSatisfy(counter.contains)
    }
}

private func sceneIsValid(_ tiles: [Tile], _ people: [Resident], _ flock: [Sheep],
                          _ relic: Relic?, _ disaster: Disaster?, _ localLegend: Int,
                          _ economy: Economy?, _ epoch: Int, _ tick: Int, _ dawn: Int,
                          _ satellites: [Int]) -> Bool {
    guard tiles.count == 24, people.count <= 48, flock.count <= 8,
          tick >= dawn, counter.contains(tick), counter.contains(dawn), epoch > 0, counter.contains(epoch),
          Legend.book.indices.contains(localLegend), localLegend > 0,
          (economy?.valid ?? true), (disaster == nil) == !people.isEmpty else { return false }
    for (i,t) in tiles.enumerated() {
        guard i == t.id, (0...3).contains(t.altitude), (0...100).contains(t.vegetation),
              (0...100).contains(t.fertility), (0...100).contains(t.moisture),
              (0...450).contains(t.shield), (0...90).contains(t.rain), (0...42).contains(t.fire),
              (0...20).contains(t.crater), counter.contains(t.repeats) else { return false }
    }
    for (i,p) in people.enumerated() {
        if let family = p.family {
            guard (0...201).contains(family.days), (1...1_000_000_000_000).contains(family.generation),
                  (family.mentor?.count ?? 0)<=64, p.child == (family.stage == .child) else { return false }
        }
        guard p.id == i, tileIDs.contains(p.home), (0...1).contains(p.x),
              (0...1).contains(p.target), counter.contains(p.lockUntil), (0..<48).contains(p.friend),
              p.distance.isFinite && p.distance >= 0 else { return false }
    }
    for (i,e) in flock.enumerated() {
        guard e.id == i, counter.contains(e.nextChoice), (0...1).contains(e.x),
              (0...1).contains(e.target) else { return false }
    }
    if let disaster {
        guard tileIDs.contains(disaster.origin), disaster.ruins.count <= 24,
              disaster.ruins.allSatisfy({ tileIDs.contains($0.tile) }),
              Set(disaster.ruins.map(\.tile)).count == disaster.ruins.count,
              (0...Disaster.recovery).contains(disaster.age), counter.contains(disaster.source),
              tiles.allSatisfy({ $0.site == nil }) else { return false }
    }
    if let relic {
        guard tileIDs.contains(relic.tile), Legend.book.indices.contains(relic.story ?? 0),
              (1...epoch).contains(relic.epoch) else { return false }
    }
    var former = 0
    for number in satellites {
        guard number > former && number <= epoch else { return false }
        former = number
    }
    return true
}

extension World {
    public var isConsistent: Bool {
        guard crisis?.valid ?? true, disaster == nil || crisis == nil,
              crisisTrace.map({ tileIDs.contains($0.tile) && (0...max(0,tick)).contains($0.tick) }) ?? true,
              sceneIsValid(tiles,people,flock,relic,disaster,localLegend,economy,epoch,tick,dawn,satellites),
              dog.map({ disaster == nil && $0.valid(flock:flock) }) ?? true,
              (-1...1).contains(windDirection), (0...65).contains(windTicks), counter.contains(food),
              counter.contains(weatherUntilDay), counter.contains(nextID), counter.contains(prediction?.day ?? 0),
              journal.count <= 512, memories.count <= 32 else { return false }
        if let pending = interruptedSearch {
            guard !pending.connected, pending.origin == nil, pending.phase != .incoming, pending.ending == nil,
                  pending.valid(nextID:nextID), lastLight == nil || lastLight?.phase == .incoming else { return false }
        }
        if let signal = lastLight {
            guard signal.valid(nextID:nextID),
                  !signal.connected || (disaster == nil && threat == nil) else { return false }
            if let origin = signal.origin {
                guard origin.seed == seed, origin.tick <= tick, origin.epoch <= epoch, signal.elapsed >= origin.recovered,
                      signal.connected || signal.ending != nil else { return false }
                if signal.connected {
                    guard origin.epoch == epoch, origin.tick+signal.elapsed-origin.recovered == tick,
                          origin.crew.allSatisfy(people.indices.contains),
                          zip(origin.crew,origin.names).allSatisfy({ people[$0.0].name == $0.1 }),
                          origin.crew.map({ people[$0].stage }) == origin.stages,
                          signal.caller == origin.names.first, signal.region == homeland,
                          signal.cause != nil, origin.prior >= .electric,
                          crisisTrace?.tick == origin.tick, crisisTrace?.kind == signal.cause,
                          crisisTrace?.tile == origin.fault, crisisTrace?.prior == origin.prior,
                          crisisTrace?.consequence != .saved && crisisTrace?.consequence != .extinction else { return false }
                }
            }
        }
        if let risk = crisis {
            guard risk.rate != .peaceful, (risk.cause ?? 0) <= nextID else { return false }
            if let warning = risk.omen {
                guard warning.kind.possible(in:self), warning.consequence.lost <= era.rawValue,
                      risk.cause != nil else { return false }
            } else if risk.cause != nil { return false }
        }
        if let hall = economy.market {
            guard hall.tile == (route == .pasture ? 9 : 2), route != .undecided, hall.startDay <= day,
                  hall.rain <= nextID, (hall.opening ?? 0) <= nextID, (hall.openDay ?? 0) <= day else { return false }
        }
        if let finds {
            guard finds.count <= Keepsake.allCases.count && Set(finds.map(\.id)).count == finds.count else { return false }
            guard Set(finds.map(\.event)).count == finds.count else { return false }
            for find in finds {
                let object = find.relic
                guard tileIDs.contains(object.tile), (1..<epoch).contains(object.epoch),
                      Legend.book.indices.contains(object.story ?? 0), object.name == find.id.name,
                      find.event > 0 && find.event <= nextID, !find.place.isEmpty && find.place.count <= 128 else { return false }
                if let linked = journal.first(where: { $0.id == find.event }) {
                    guard linked.kind == .discovery, linked.tile == object.tile, linked.epoch == object.epoch+1,
                          linked.title.contains(object.name) else { return false }
                }
            }
        }
        var eventID = 0
        for e in journal {
            guard e.id > eventID && e.id <= nextID, (1...epoch).contains(e.epoch),
                  (1...tick / Self.ticksPerDay+1).contains(e.day), (0...tick).contains(e.tick),
                  tileIDs.contains(e.tile), Legend.book.indices.contains(e.story ?? 0), (e.placeName?.count ?? 0) <= 128,
                  e.cast?.valid ?? true, counter.contains(e.cause ?? 0), counter.contains(e.frameID ?? 0)
            else { return false }
            if let scene = e.radio {
                guard scene.connected, e.kind == .rescue, scene.valid(nextID:e.id) else { return false }
            }
            if let song = e.song {
                guard e.kind == .festival, e.tile == ValleySong.tile, (1...7).contains(song) else { return false }
            }
            if let scene = e.meeting {
                guard e.kind == .story && e.story == nil && e.tile == scene.tile && e.era >= scene.era else { return false }
            }
            eventID = e.id
        }
        var frameID = 0
        for m in memories {
            guard m.dog.map({ m.disaster == nil && $0.valid(flock:m.flock) }) ?? true,
                  m.id > frameID && m.id <= nextID, m.epoch <= epoch, m.tick <= tick, counter.contains(m.food ?? 0),
                  sceneIsValid(m.tiles,m.people,m.flock,m.relic,m.disaster,m.localLegend,m.economy,
                               m.epoch,m.tick,m.dawn,m.satellites) else { return false }
            frameID = m.id
        }
        return true
    }
}

extension GameFile {
    var valid: Bool {
        if let cast = pendingImpact, !cast.valid || cast.spell != .meteor || world.disaster != nil || world.listening != nil { return false }
        let duration = 0.0...1_000_000_000_000.0
        guard world.lastLight == nil || world.lastLight?.origin != nil else { return false }
        return version == Self.version && savedAt.timeIntervalSince1970.isFinite &&
            duration.contains(timetable.seconds) && duration.contains(timetable.trainSeconds) &&
            (0...24).contains(timetable.animatedHour) && world.isConsistent
    }
}
