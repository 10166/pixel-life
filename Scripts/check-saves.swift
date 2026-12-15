import Foundation

/// Recreate the last checkpoint of the seed-79 diagnostic without
/// opening a player's saves. Use the same world for both strategies.
private func checkpoint() throws -> GameFile {
    var world = World.showcase(.orbital,seed:79)
    for _ in 0..<214_639 { world.step(crises:.frequent) }
    guard world.tick == 214_639, world.expectsCrisis, world.threat?.kind == .war, world.epoch == 2,
          world.memories.count == 32 else { throw SaveFailure.invalid }
    return GameFile(world:world)
}

private struct Timing {
    var regular: [Double] = []
    var crisis: [Double] = []

    func show(_ method: String) {
        for (name,times) in [("regular",regular),("crisis",crisis)] {
            let sorted = times.sorted(), n = sorted.count
            let median = (sorted[(n-1)/2]+sorted[n/2])/2
            let p95 = sorted[(95*n+99)/100-1]
            print(method,name,"n=\(n)",String(format:"median=%.2fms p95=%.2fms",median,p95))
        }
    }
}

private func measure(_ block: () throws -> Void) rethrows -> Double {
    let start = ProcessInfo.processInfo.systemUptime
    try block()
    return (ProcessInfo.processInfo.systemUptime-start)*1000
}

private func compare(in directory: URL, before: GameFile) throws {
    let folder = directory.appendingPathComponent("SaveCheck-"+UUID().uuidString,isDirectory:true)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:false)
    defer { try? FileManager.default.removeItem(at:folder) }
    let writer = DispatchQueue(label:"com.pixel-life.save",qos:.utility)
    let stores = ["separate","paired"].map { SaveStore(folder:folder.appendingPathComponent($0)) }
    var times = [Timing(),Timing()]
    var after = before
    after.world.step(crises:.frequent)
    guard after.world.crisisTrace?.tick == after.world.tick,
          before.world.era == .village, after.world.era == .camp else { throw SaveFailure.invalid }
    for store in stores { try store.write(before) }
    // Warm up both paths, then alternate which one goes first. Rotate a
    // real previous.plist on each write. Read-back is outside the timer.
    for round in 0...48 {
        var frame = before
        frame.savedAt = Date(timeIntervalSinceReferenceDate:800_000_000+Double(round))
        after.savedAt = frame.savedAt
        for i in [round%2,1-round%2] {
            let disk = stores[i]
            let regular = try measure {
                try writer.sync {
                    let target = i == 0 ? SaveStore(folder:disk.folder) : disk
                    try target.write(frame)
                }
            }
            let crisis = try measure {
                try writer.sync {
                    if i == 0 {
                        let target = SaveStore(folder:disk.folder)
                        try target.write(frame,as:.beforeCrisis)
                        try target.write(after)
                    } else {
                        try disk.write(after,beforeCrisis:frame)
                    }
                }
            }
            if round > 0 {
                times[i].regular.append(regular)
                times[i].crisis.append(crisis)
            }
            guard try disk.read(.current) == after, try disk.read(.beforeCrisis) == frame,
                  try disk.read(.backup) == frame else { throw SaveFailure.invalid }
        }
    }
    times[0].show("separate")
    times[1].show("paired")
}

@main enum CheckSaves {
    static func main() {
        do { try run() }
        catch {
            print("FAIL save test",error)
            exit(1)
        }
    }

    static func run() throws {
        let before = try checkpoint()
        let system = FileManager.default.temporaryDirectory
        let local = URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent(".build")
        print("System temporary directory")
        try compare(in:system,before:before)
        let key = URLResourceKey.volumeIdentifierKey
        let a = try system.resourceValues(forKeys:[key]).volumeIdentifier
        let b = try local.resourceValues(forKeys:[key]).volumeIdentifier
        if a?.isEqual(b) != true {
            print("Project volume")
            try compare(in:local,before:before)
        }
        print("PASS all current, checkpoint and backup files match")
    }
}
