import SwiftUI
import WorldCore
import PixelArt

extension Host {
    func startTour() {
        guard section == .watch else { return }
        disarm()
        followTrain = false
        subject = nil
        skipScene = false
        tour = RiverTour()
        guiding = true
    }

    func endTour() {
        guard guiding else { return }
        guiding = false
        skipScene = false
        cameraView?.content.removeAnimation(forKey:"dissolve")
        tour = RiverTour()
    }

    func guideCamera(_ shown: World, scene: inout SceneInput, street: StreetLayout) -> Double {
        let count = tour.changes
        let paused = momentary.map { $0 == .hold } ?? prefs.pause
        tour.observe(shown,scene,skip:skipScene,paused:paused)
        skipScene = false
        guard let shot = tour.shot else { return camera }
        let destination = shot.center(in:street)
        let changed = tour.changes != count
        if changed && !reduced && !prefs.quiet && abs(destination-camera) > 0.028 {
            let fade = CATransition()
            fade.type = .fade
            fade.duration = 0.21
            cameraView?.content.add(fade,forKey:"dissolve")
        }
        if shot.subject == .launch && !reduced && !prefs.quiet && scene.time-tour.began < 5.6 {
            scene.playback = .launch(scene.time-tour.began)
            scene.launch = true
            scene.showSun = false
            scene.showMoon = false
        }
        camera = destination
        let tile = World.tile(at:destination)
        if tile != selection { selection = tile }
        else if changed { objectWillChange.send() }
        return camera
    }
}

struct TourView: View {
    @ObservedObject var host: Host
    let shot: RiverShot
    private var activity: String {
        if shot.subject == .station, let rail = Rail(era:host.world.era),
           let stop = StationStop(rail,at:host.timetable.trainSeconds,reduced:host.reduced) {
            return stop.activity + "。"
        }
        if shot.subject == .dog && host.world.dog?.escort != nil {
            return host.world.flockDescription(.dog)
        }
        return shot.caption
    }

    var body: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:8) {
                Image(systemName:"viewfinder").foregroundStyle(Color.script)
                Text(shot.title).font(.system(size:17,weight:.bold,design:.serif)).lineLimit(1)
                Spacer()
                Text(host.world.tiles[host.selection].name).footnoteStyle()
            }
            Text(activity).font(.system(size:14)).lineSpacing(4).lineLimit(3)
            Spacer(minLength:0)
            HStack(spacing:10) {
                if let id = shot.event, let entry = host.world.journal.first(where:{ $0.id == id }) {
                    Button { host.reveal(entry) } label: {
                        Label("读这段往事",systemImage:"book")
                    }.buttonStyle(FlatButton(ink:.script,paper:.parchment))
                }
                Spacer(minLength:0)
                if host.world.disaster == nil {
                    Button { host.skipScene = true } label: {
                        HStack(spacing:5) {
                            Text("下一处")
                            Image(systemName:"forward.end.fill").font(.system(size:10))
                        }
                    }.buttonStyle(FlatButton(ink:.script,border:.rule))
                }
            }
        }
    }
}
