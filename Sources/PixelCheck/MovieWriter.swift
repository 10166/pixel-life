import Foundation
import PixelArt

extension Cinema: PixelMovie {
    var sceneLengths: [Int] { Self.shots.map(\.frames) }
    func pcm() -> [Int16] { FilmAudio().pcm() }
}

func writeFilm(_ path: String) async throws {
    let destination = URL(fileURLWithPath:path)
    try FileManager.default.createDirectory(at:destination.deletingLastPathComponent(),withIntermediateDirectories:true)
    let stills = URL(fileURLWithPath:".build/Cinema",isDirectory:true)
    let result = try await FilmEncoder.write(to:destination,stills:stills,make:{ Cinema() })
    print(result.summary)
    print("Film · \(path)")
}

import WorldCore

func writeStories(_ path: String) async throws {
    let folder = URL(fileURLWithPath:path,isDirectory:true)
    try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
    let inspector = URL(fileURLWithPath:".build/Stories",isDirectory:true)
    try FileManager.default.createDirectory(at:inspector,withIntermediateDirectories:true)
    var field = World(seed:1206)
    field.perform(Cast(.rain,tile:2))
    for _ in 0..<3 { field.perform(Cast(.bolt,tile:14)) }
    while field.day < 100 { field.step(override:.rain) }
    while field.era < .electric && field.day < 300 { field.step() }
    field.perform(Cast(.bolt,tile:14))
    while !field.hasLaunched && field.day < 450 { field.step() }
    guard field.hasLaunched else { throw CheckFailure(text:"lost the launch") }
    let original = field
    field.perform(Cast(.meteor,tile:12,held:1.5))
    for _ in 0..<Disaster.recovery { field.step() }
    while field.encounter(.star) == nil && field.day < 380 { field.step() }
    let witnessed = field
    let work = inspector.appendingPathComponent(UUID().uuidString,isDirectory:true)
    try FileManager.default.createDirectory(at:work,withIntermediateDirectories:true)
    defer { try? FileManager.default.removeItem(at:work) }
    let target = work.appendingPathComponent("earlier.mp4")
    let earlier = Data("earlier export".utf8)
    try earlier.write(to:target)
    let interrupted = Task.detached {
        try await FilmEncoder.write(to:target,make:{ RiverFilm(RiverStory(.rain,in:original),archive:original) }) { t in
            if t >= 0.05 { withUnsafeCurrentTask { task in task?.cancel() } }
        }
    }
    do {
        _ = try await interrupted.value
        throw CheckFailure(text:"cancellation was ignored")
    } catch is CancellationError {}
    try check(try Data(contentsOf:target) == earlier,"cancelled film changed a prior export")
    let leftovers = try FileManager.default.contentsOfDirectory(atPath:work.path).filter { !$0.hasPrefix("._") }
    try check(leftovers == ["earlier.mp4"],"partial movie was left behind: " + leftovers.joined(separator:", "))
    print("PASS  interrupted movie, previous file preserved, scratch removed")
    for act in RiverAct.allCases {
        let source = act == .stars ? witnessed : original
        let story = RiverStory(act,in:source)
        let url = folder.appendingPathComponent(act.name + ".mp4")
        let stills = inspector.appendingPathComponent(act.name,isDirectory:true)
        let result = try await FilmEncoder.write(to:url,stills:stills,make:{ RiverFilm(story,archive:source) })
        try check(result.frames == Int((story.duration*24).rounded()),"missing chronicle frames")
        print("\(result.summary) · \(act.name) · \(story.pages.count) scenes")
    }
}

func writeLastLight(_ path: String) async throws {
    let destination = URL(fileURLWithPath:path)
    try FileManager.default.createDirectory(at:destination.deletingLastPathComponent(),withIntermediateDirectories:true)
    var w = World.showcase(.orbital,seed:79,homeland:.jiangnan)
    for _ in 0..<1_530 { w.step(crises:.frequent) }
    try check(w.listening?.cause == .runawayAI && w.era == .electric,"missing North Gate failure")
    for _ in 0..<1_800 {
        guard let live = w.listening else { throw CheckFailure(text:"Lost receiver") }
        if live.phase == .searching { w.radio(.tune(live.frequency)) }
        if live.phase == .decision { break }
        w.stepRadio()
    }
    guard w.radio(.finish(.passage)), let story = w.listening, let film = LastLightFilm(story,district:w) else {
        throw CheckFailure(text:"Lost the last ferry")
    }
    let original = w
    let stills = URL(fileURLWithPath:".build/LastLight",isDirectory:true)
    let report = try await FilmEncoder.write(to:destination,stills:stills,make:{ film })
    try check(report.frames == 38*24 && w == original,"The rescue film changed its world")
    print(report.summary)
    print("Film · \(path)")
}
