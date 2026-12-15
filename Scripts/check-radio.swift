import Foundation

// Create and verify a normal world on its first blackout tick. Each
// invocation replays the same actual crisis rather than editing the save file.
@main enum SignalProbe {
    static func main() throws {
        let args = CommandLine.arguments
        guard args.count == 3 else { throw SaveFailure.invalid }
        let work = URL(fileURLWithPath:args[1],isDirectory:true).resolvingSymlinksInPath()
        guard work.lastPathComponent.hasPrefix("Signal-"),
              work.deletingLastPathComponent().lastPathComponent == "RadioAudit" else { throw SaveFailure.invalid }
        let store = SaveStore(folder:work.appendingPathComponent("files"))
        var w = World.showcase(.orbital,seed:79)
        for _ in 0..<1_530 { w.step(crises:.frequent) }
        guard w.listening?.phase == .incoming, w.listening?.cause == .runawayAI, w.era == .electric,
              w.crisisTrace?.consequence == .retreat, w.listening?.origin?.tick == 1_530 else { throw SaveFailure.invalid }
        if args[2] == "prepare" {
            guard !store.exists(.current) else { throw SaveFailure.invalid }
            try store.write(GameFile(world:w))
            print("PASS natural call · tick \(w.tick) · AI · era 6 → 5")
            return
        }
        var loaded = try store.read(.current)
        guard let story = loaded.world.lastLight, story.elapsed <= 2_000_000 else { throw SaveFailure.invalid }
        let steps = args[2] == "return" ? story.elapsed - LastLight.restoreTicks : story.elapsed
        guard (0...2_500).contains(steps) else { throw SaveFailure.invalid }
        for _ in 0..<steps { w.step(crises:.peaceful) }
        guard w.tick == 1_530+steps else { throw SaveFailure.invalid }
        switch args[2] {
        case "first":
            guard w == loaded.world, story.phase == .home, story.connected,
                  (96...110).contains(story.elapsed) else { throw SaveFailure.invalid }
            print("PASS interruption · first \(story.elapsed) ticks · \(story.atHome) at shelter")
        case "dawn":
            guard w == loaded.world, story.connected, story.phase == .decision,
                  story.atHome == 8, story.heard.isEmpty, w.radio(.finish(.passage)), w.radio(.rebuild)
            else { throw SaveFailure.invalid }
            loaded.world = w
            try store.write(loaded)
            print("PASS all \(story.elapsed) rescue ticks · 8 at shelter · same timeline at \(w.tick)")
        case "return":
            let prior = w.food
            guard w.radio(.finish(.passage)), w.radio(.rebuild),
                  loaded.world.tick > w.tick+LastLight.restoreTicks, loaded.world.tick < w.tick+100 else { throw SaveFailure.invalid }
            while w.tick < loaded.world.tick { w.step(crises:.peaceful) }
            guard w == loaded.world, w.nightMemory == story, story.ending == .passage,
                  w.food == prior+w.people.count, !story.connected else { throw SaveFailure.invalid }
            print("PASS river clock resumed · tick \(w.tick) · rescue log intact")
        default: throw SaveFailure.invalid
        }
    }
}
