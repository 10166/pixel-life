import Foundation
import WorldCore

func verifyDamage() throws {
    typealias Object = [String:Any]
    func change(_ value: Any, at path: ArraySlice<String>, to replacement: Any?) -> Any {
        guard let name = path.first else { return replacement as Any }
        if var items = value as? [Any], let i = Int(name) {
            items[i] = change(items[i],at:path.dropFirst(),to:replacement)
            return items
        }
        var dictionary = value as! Object
        if path.count == 1 { dictionary[name] = replacement }
        else { dictionary[name] = change(dictionary[name]!,at:path.dropFirst(),to:replacement) }
        return dictionary
    }
    func replaced(_ game: GameFile, _ path: String, with value: Any?) throws -> Data {
        let bytes = try PropertyListEncoder().encode(game)
        let root = try PropertyListSerialization.propertyList(from:bytes,options:[],format:nil)
        let keys = path.components(separatedBy:".")
        let changed = change(root,at:keys[...],to:value)
        return try PropertyListSerialization.data(fromPropertyList:changed,format:.binary,options:0)
    }
    func rejected(_ file: GameFile, _ key: String, _ replacement: Any) throws {
        let blob = try replaced(file,key,with:replacement)
        let decoding = Result { try SaveStore.decode(blob) }
        guard case .failure(SaveFailure.invalid) = decoding else {
            throw CheckFailure(text:"damaged \(key) should have been rejected")
        }
    }
    var town = World(seed:1206)
    town.perform(Cast(.rain,tile:4))
    let file = GameFile(world:town,pendingImpact:Cast(.meteor,tile:15,held:1.6))
    try rejected(file,"world.tiles.1.id",24)
    try rejected(file,"world.tiles.4.altitude",-2)
    try rejected(file,"world.people.2.id",-1)
    try rejected(file,"world.memories.0.people.0.home",24)
    try rejected(file,"world.memories.0.tiles.2.moisture",101)
    try rejected(file,"world.windDirection",Int.max)
    try rejected(file,"world.economy.campTile",23)
    try rejected(file,"pendingImpact.end",24)
    try rejected(file,"pendingImpact.start",-1)
    try rejected(file,"pendingImpact.spell",Spell.rain.rawValue)
    try rejected(file,"timetable.seconds",Double.infinity)
    try rejected(file,"timetable.trainSeconds",-0.1)
    try rejected(file,"world.people.0.target",Double.nan)
    try rejected(file,"world.dog.x",Double.nan)
    try rejected(file,"world.dog.escort",2)
    try rejected(file,"world.memories.0.dog.coat",3)
    let preDog = try SaveStore.decode(replaced(file,"world.dog",with:nil))
    var migrated = preDog.world
    migrated.step()
    try check(migrated.dog?.name == town.dog?.name && migrated.isConsistent,"older save adopts a sheepdog")
    try rejected(file,"world.journal.\(town.journal.count-1).cast.end",24)
    town.perform(Cast(.meteor,tile:17,held:2))
    let aftermath = GameFile(world:town)
    try rejected(aftermath,"world.disaster.ruins.0.tile",24)
    try rejected(aftermath,"world.disaster.epicenter",24)
    try rejected(aftermath,"world.relic.story",12)
    try rejected(aftermath,"world.disaster.age",1000)
    for _ in 0..<600 { town.step() }
    let recovered = GameFile(world:town)
    try rejected(recovered,"world.finds.0.relic.tile",24)
    try rejected(recovered,"world.finds.0.relic.epoch",2)
    try rejected(recovered,"world.finds.0.relic.story",12)
    try rejected(recovered,"world.finds.0.relic.name","?")
    try rejected(recovered,"world.finds.0.event",1)
    try rejected(recovered,"world.finds.0.place","")
    let original = try SaveStore.decode(replaced(recovered,"world.finds",with:nil))
    try check(original.world.collection == town.collection,"migrate the last genuine discovery from a v1 save")
    let old = try SaveStore.decode(replaced(aftermath,"world.disaster.epicenter",with:nil))
    try check(old.world.disaster?.origin == 12,"early v1 saves select a central origin")
    let folder = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        .appendingPathComponent(".build/Checks/"+UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:folder) }
    let store = SaveStore(folder:folder)
    try store.write(file)
    try store.write(aftermath)
    let legacy = try replaced(aftermath,"version",with:1)
    try legacy.write(to:store.url(.current))
    try check(try store.read(.current) == aftermath,"legacy slot upgraded only in memory")
    try store.write(file)
    let preserved = folder.appendingPathComponent("Archive-v1/bay.plist")
    try check(try Data(contentsOf:preserved) == legacy && store.read(.backup) == aftermath,"v1 bytes preserved")
    try store.write(aftermath)
    let newer = GameFile.version+1
    let future = try replaced(aftermath,"version",with:newer)
    try future.write(to:store.url(.current))
    do { _ = try store.restore(); throw CheckFailure(text:"must refuse newer main over old backup") }
    catch SaveFailure.unsupported(let value) where value == newer {}
    do { try store.write(file); throw CheckFailure(text:"must not overwrite newer main") }
    catch SaveFailure.unsupported(let value) where value == newer {}
    try check(try store.read(.backup) == file && Data(contentsOf:store.url(.current)) == future,
              "newer version and fallback left intact")
    try future.write(to:store.url(.beforeImpact))
    do { try store.write(file,as:.beforeImpact); throw CheckFailure(text:"newer snapshot overwritten") }
    catch SaveFailure.unsupported(let value) where value == newer {}
    try check(try Data(contentsOf:store.url(.beforeImpact)) == future,"preserve future snapshot")
    let present = try PropertyListEncoder().encode(file)
    try present.write(to:store.url(.current))
    try future.write(to:store.url(.backup))
    do { try store.write(aftermath); throw CheckFailure(text:"newer backup overwritten") }
    catch SaveFailure.unsupported(let value) where value == newer {}
    try check(try Data(contentsOf:store.url(.backup)) == future && Data(contentsOf:store.url(.current)) == present,
              "preserve future backup")
    try future.write(to:store.url(.beforeCrisis))
    do { try store.write(file,as:.beforeCrisis); throw CheckFailure(text:"newer crisis snapshot overwritten") }
    catch SaveFailure.unsupported(let value) where value == newer {}
    try check(try Data(contentsOf:store.url(.beforeCrisis)) == future,"preserve future calamity snapshot")
    print("PASS  27 damaged fields, preserved v1 bytes and newer versions in all four slots")
}

func testBays() throws {
    let folder = URL(fileURLWithPath:FileManager.default.currentDirectoryPath)
        .appendingPathComponent(".build/Checks/"+UUID().uuidString)
    defer { try? FileManager.default.removeItem(at:folder) }
    let shelf = BayLibrary(folder:folder)
    let beginning = Date(timeIntervalSinceReferenceDate:600_000_000)
    var starting = GameFile(world:World(seed:1206),date:beginning)
    starting.preferences.offline = true
    starting.preferences.firstRun = false
    starting.preferences.pace = .four
    try shelf.store(0).write(starting)
    try shelf.store(0).write(starting,as:.beforeImpact)
    let empty = try shelf.read()
    try check(empty.active == 0 && shelf.store(0).folder == folder,"legacy path")
    var (index,copy) = try shelf.switchTo(.fork(name:"另一场雨"),index:empty,current:starting,now:beginning)
    try check(starting == copy && index.items.count == 2 && index.active == 1,"fork begins at the same tick and random state")
    try check(!shelf.store(1).exists(.beforeImpact),"a fork must not use its parent's impact")
    copy.world.perform(Cast(.rain,tile:8))
    for _ in 0..<1950 { copy.world.step() }
    copy.preferences.sound = true
    copy.preferences.pace = .sixteen
    copy.preferences.crisisRate = .frequent
    copy.world.chooseHomeland(.jiangnan)
    let branch = copy.world
    try check(try shelf.store(0).read(.current) == starting,"changes do not cross worlds")
    let late = beginning.addingTimeInterval(30*86400)
    let (home, original) = try shelf.switchTo(.resume(0),index:index,current:copy,now:late)
    try check(original.world == starting.world && original.savedAt == late && original.preferences.pace == .four &&
              original.preferences.crisisRate == nil && original.world.fixedHomeland == nil &&
              original.preferences.sound,"inactive slots do not catch up or restore privacy settings")
    try check(try shelf.read() == home && shelf.store(0).read(.beforeImpact) == starting,"selection and snapshot persist")
    var sibling = original
    sibling.world.perform(Cast(.rain,tile:2))
    for _ in 0..<1950 { sibling.world.step() }
    try check(sibling.world.route == .pasture && branch.route == .fields,"same seed with two different rains")
    let damaged = shelf.store(1)
    let bytes = try Data(contentsOf:damaged.url(.current))
    let backup = try Data(contentsOf:damaged.url(.backup))
    try Data("invalid".utf8).write(to:damaged.url(.current))
    try Data("invalid".utf8).write(to:damaged.url(.backup))
    let failed = Result { try shelf.switchTo(.resume(1),index:home,current:sibling,now:late) }
    guard case .failure = failed else { throw CheckFailure(text:"failed read must not switch world") }
    try check(try shelf.read() == home,"failed selection keeps current world")
    try bytes.write(to:damaged.url(.current))
    try backup.write(to:damaged.url(.backup))
    (index,copy) = try shelf.switchTo(.resume(1),index:home,current:sibling,now:late)
    try check(copy.world == branch && copy.preferences.pace == .sixteen && copy.preferences.crises == .frequent &&
              copy.world.fixedHomeland == .jiangnan,"resume exact fork including its craft and event frequency")
    do {
        _ = try shelf.switchTo(.fork(name:"初到苇湾"),index:index,current:copy)
        throw CheckFailure(text:"duplicate name")
    } catch BayIssue.duplicate {}
    do {
        _ = try shelf.switchTo(.resume(0),index:home,current:copy)
        throw CheckFailure(text:"stale catalog")
    } catch BayIssue.changed {}
    // Simulate a crash after a new slot was allocated but before the index changed.
    try shelf.store(2).write(starting)
    let fresh = try shelf.switchTo(.fresh(name:"听见/星星",seed:.max),index:index,current:copy)
    try check(fresh.0.active == 3 && fresh.1.world == World(seed:.max) && fresh.1.world.tick == 0,
              "start with an explicit seed without using the name as a path")
    try check(try shelf.store(2).read(.current) == starting,"never overwrite interrupted creation")
    let reloaded = try BayLibrary(folder:folder).read()
    try check(try reloaded.active == 3 && shelf.store(reloaded.active).read(.current) == fresh.1,
              "relaunch opens selected bay")
    print("PASS  fork, fresh seed, independent clocks, mirrored privacy, two routes, interrupted writes and relaunch")
}
