import Foundation

/// Independent control for a continuous run from six founders. Only the
/// seed, the normal event rate and each observed tick feed the simulation.
@main enum NaturalCheck {
    static func main() throws {
        guard CommandLine.arguments.count == 2 else { throw SaveFailure.invalid }
        let root = URL(fileURLWithPath:CommandLine.arguments[1],isDirectory:true)
        let captures = root.appendingPathComponent("Samples",isDirectory:true)
        let files = try FileManager.default.contentsOfDirectory(at:captures,includingPropertiesForKeys:nil)
            .filter { $0.pathExtension == "plist" && !$0.lastPathComponent.hasPrefix(".") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        let last = root.appendingPathComponent("files/bay.plist")
        var w = World(seed:1_316)
        var causes = Set<Calamity>(), regions = Set<Homeland>(), years = Set<Int>()
        var saved = Set<Int>(), gathered = Set<Int>(), rebuilt = Set<Int>()
        var events = 0, nights = 0, mornings = 0
        for f in files + [last] {
            let file = try SaveStore.decode(Data(contentsOf:f))
            let sample = file.world
            guard file.preferences.crises == .usual, file.preferences.pace == .sixteen,
                  sample.seed == w.seed, (w.tick...1_500_000).contains(sample.tick) else {
                throw SaveFailure.invalid
            }
            while w.tick < sample.tick {
                let wasDark = w.listening != nil
                w.step(crises:.usual)
                if w.crisisTrace?.tick == w.tick { events += 1 }
                if !wasDark, let party = w.listening, let cause = party.cause, let town = party.origin {
                    guard w.tick == town.tick, town.seed == w.seed, w.epoch == town.epoch,
                          w.crisisTrace?.kind == cause, w.crisisTrace?.tick == w.tick,
                          town.crew.map({ w.people[$0].name }) == town.names,
                          years.insert(w.epoch).inserted else { throw SaveFailure.invalid }
                    causes.insert(cause)
                    regions.insert(w.homeland)
                    nights += 1
                    print("OUTAGE \(nights) tick=\(w.tick) epoch=\(w.epoch) day=\(w.day) \(w.homeland.rawValue) \(cause.rawValue) residents=\(w.people.count)")
                }
                if wasDark && w.listening == nil {
                    guard let story = w.nightMemory, story.atHome == 8, story.ending == .lights,
                          w.tiles[World.stationTile].shield == World.ticksPerDay else { throw SaveFailure.invalid }
                    mornings += 1
                }
            }
            guard sample == w, sample.isConsistent else {
                print("Diverged at \(f.lastPathComponent) tick=\(sample.tick)")
                throw SaveFailure.invalid
            }
            if sample.nightWarning && sample.expectsCrisis { saved.insert(sample.epoch) }
            if let search = sample.listening, search.phase == .decision, search.atHome == 8 {
                gathered.insert(sample.epoch)
            }
            if sample.nightMemory?.ending == .lights { rebuilt.insert(sample.epoch) }
        }
        guard nights == 4, mornings == nights, regions.count == 3, causes.count == 3,
              saved == years, gathered == years, rebuilt == years else { throw SaveFailure.invalid }
        print("PASS natural · \(events) events · \(nights) nights · \(mornings) recoveries · \(files.count+1) exact saves · tick \(w.tick)")
    }
}
