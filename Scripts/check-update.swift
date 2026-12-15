// Compile with Sources/ReleaseKit/*.swift. All destructive tests operate
// exclusively on a fresh copy of the old package and a disposable save.
import Foundation
import AppKit

@main
struct UpdateCheck {
    enum Failure: Error { case check(String) }

    static func require(_ ok: Bool, _ message: String) throws {
        if !ok { throw Failure.check(message) }
    }

    static func run(_ path: String, _ arguments: [String]) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath:path)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        try require(process.terminationStatus == 0, "Failed \(path)")
    }

    static func saved(_ folder: URL) throws -> (seed: UInt64, tick: Int) {
        let save = try Data(contentsOf:folder.appendingPathComponent("bay.plist"))
        let file = try PropertyListSerialization.propertyList(from:save,format:nil) as? [String:Any]
        guard let world = file?["world"] as? [String:Any], let seed = world["seed"] as? UInt64,
              let tick = world["tick"] as? Int else { throw Failure.check("Missing save") }
        return (seed,tick)
    }

    @MainActor
    static func test() async throws {
        let online = CommandLine.arguments.contains("--online")
        let fm = FileManager.default
        let root = URL(fileURLWithPath:fm.currentDirectoryPath)
        let build = root.appendingPathComponent("build")
        let release: Release
        let archive: Data
        if online {
            release = try await GitHubFeed.check()
            archive = try await GitHubFeed.download(release) { _ in }
        } else {
            release = try Release(signed:Data(contentsOf:build.appendingPathComponent("Pixel-Life-Update.json")))
            archive = try Data(contentsOf:build.appendingPathComponent("一寸文明-macOS.zip"))
        }
        try release.verify(archive)
        let latest = build.appendingPathComponent("一寸文明.app")
        let expected = try Installation(at:latest)
        try require(release.version == expected.version && release.metadata.build == expected.build &&
                    !release.succeeds(expected),"Release doesn't match local application")
        print("PASS \(online ? "GitHub Releases" : "local") v\(release.version) · authenticated \(release.size) bytes · no update for current version")

        let name = "Update-\(UUID().uuidString)"
        let local = CommandLine.arguments.contains("--external")
        let base = local ? root.appendingPathComponent(".build") : fm.temporaryDirectory
        let directory = base.appendingPathComponent(name,isDirectory:true)
        let saves = fm.temporaryDirectory.appendingPathComponent(name+"-data",isDirectory:true)
        try fm.createDirectory(at:directory,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:directory); try? fm.removeItem(at:saves) }
        let destination = directory.appendingPathComponent("苇湾 样本.app",isDirectory:true)
        let oldVersion: String
        if release.version == "1.0.1" || CommandLine.arguments.contains("--legacy") { oldVersion = "1.0" }
        else if release.version == "1.1" || CommandLine.arguments.contains("--v101") { oldVersion = "1.0.1" }
        else if release.version == "1.1.1" || CommandLine.arguments.contains("--v11") { oldVersion = "1.1" }
        else if release.version == "1.2" || CommandLine.arguments.contains("--v111") { oldVersion = "1.1.1" }
        else { oldVersion = "1.2" }
        let baseline = root.appendingPathComponent(".build/Release-"+oldVersion+"/build/一寸文明.app")
        if fm.fileExists(atPath:baseline.path) {
            try run("/usr/bin/ditto",[baseline.path,destination.path])
        } else {
            try run("/usr/bin/ditto",[latest.path,destination.path])
            let info = destination.appendingPathComponent("Contents/Info.plist").path
            try run("/usr/bin/plutil",["-replace","CFBundleShortVersionString","-string",oldVersion,info])
            let oldBuild = ["1.0":"1","1.0.1":"2","1.1":"3","1.1.1":"4","1.2":"5"][oldVersion] ?? "1"
            try run("/usr/bin/plutil",["-replace","CFBundleVersion","-string",oldBuild,info])
            try run("/usr/bin/codesign",["--force","--sign","-","--timestamp=none","--options","runtime",destination.path])
        }
        let before = try Installation(at:destination)
        try require(release.succeeds(before),"No upgrade path from \(before.version)")
        let arguments = ["--probe","--profile","--soak","--data",saves.path,"--duration","3"]
        let executable = destination.appendingPathComponent("Contents/MacOS/PixelLife")
        try run(executable.path,arguments+["--fresh","--seed","61206"])
        let oldSave = try saved(saves)
        let original = try Data(contentsOf:saves.appendingPathComponent("bay.plist"))
        let oldPlist = try PropertyListSerialization.propertyList(from:original,format:nil) as? [String:Any]
        try require(oldSave.seed == 61206 && oldSave.tick>0,"Original save not ready")
        var corrupt = archive
        corrupt[corrupt.count/2] ^= 1
        do {
            _ = try StagedUpdate(archive:corrupt,release:release,replacing:destination,current:before)
            throw Failure.check("Corrupt archive was accepted")
        } catch UpdateIssue.archive {}
        let interrupted = try StagedUpdate(archive:archive,release:release,replacing:destination,current:before)
        try Data([0]).write(to:interrupted.candidate.appendingPathComponent("Contents/Resources/AppIcon.icns"))
        do { try interrupted.commit(); throw Failure.check("Changed app was accepted") }
        catch UpdateIssue.bundle {}
        interrupted.discard()
        try require(try Installation(at:destination) == before,"Old application replaced too early")
        print("PASS corrupt ZIP and broken resource signature rejected, original unchanged")
        let staged = try StagedUpdate(archive:archive,release:release,replacing:destination,current:before)
        try staged.commit()
        try require(try Installation(at:destination) == expected,"Missing installed app")
        try staged.restore()
        try require(try Installation(at:destination) == before,"Rollback failed")
        try require(try saved(saves) == oldSave,"Rollback changed saved world")
        staged.discard()
        print("PASS post-swap rollback to \(before.version), previous world intact")
        let update = try StagedUpdate(archive:archive,release:release,replacing:destination,current:before)
        try update.commit()
        let pid = try await update.relaunch(arguments:arguments)
        guard let instance = NSRunningApplication(processIdentifier:pid) else { throw Failure.check("No app after relaunch") }
        try require(instance.bundleURL?.standardizedFileURL.path == destination.standardizedFileURL.path,
                    "Started in wrong location")
        update.discard()
        let deadline = ProcessInfo.processInfo.systemUptime+15
        while !instance.isTerminated && ProcessInfo.processInfo.systemUptime < deadline {
            try await Task.sleep(for:.milliseconds(100))
        }
        try require(instance.isTerminated && !fm.fileExists(atPath:update.directory.path),"Staging directory or process left behind")
        let resumed = try saved(saves)
        try require(resumed.seed == oldSave.seed && resumed.tick>oldSave.tick,"Save didn't advance")
        try require(try Installation(at:destination) == expected,"New version not installed")
        if let version = oldPlist?["version"] as? Int, version < 3 {
            let copy = try Data(contentsOf:saves.appendingPathComponent("Archive-v\(version)/bay.plist"))
            let current = try Data(contentsOf:saves.appendingPathComponent("bay.plist"))
            let plist = try PropertyListSerialization.propertyList(from:current,format:nil) as? [String:Any]
            try require(copy == original && (plist?["version"] as? Int) == 3,"v\(version) migration backup mismatch")
            print("PASS preserved exact original game bytes on v\(version) → v3 migration")
        }
        print("PASS \(local ? "checkout" : "temporary volume") · \(before.version) → \(expected.version), LaunchServices in-place restart, seed \(resumed.seed) tick \(oldSave.tick) → \(resumed.tick)")
    }

    static func main() async {
        do { try await test() }
        catch {
            FileHandle.standardError.write(Data("FAIL update test · \(error)\n".utf8))
            exit(1)
        }
    }
}
