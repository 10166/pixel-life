import AppKit
import AVFAudio
import PixelArt
import WorldCore

private actor MockWeather {
    private var calls = 0
    func response(_ request: URLRequest) throws -> Data {
        guard let url = request.url, url.host == "api.open-meteo.com",
              url.query?.contains("latitude=31.23&longitude=121.47") == true else { throw URLError(.badURL) }
        calls += 1
        if calls == 2 { throw URLError(.notConnectedToInternet) }
        if calls == 3 { return Data("{}".utf8) }
        return Data(#"{"current":{"weather_code":63,"wind_speed_10m":17.5},"daily":{"sunrise":[79200],"sunset":[122400]},"utc_offset_seconds":28800}"#.utf8)
    }
}

@MainActor
private final class SimulatedOutput: RhythmSource {
    private(set) var meter: RhythmMeter?
    var callback: (@MainActor @Sendable (RhythmState) -> Void)?
    private(set) var stops = 0
    func start(_ meter: RhythmMeter, report: @escaping @MainActor @Sendable (RhythmState) -> Void) {
        self.meter = meter
        callback = report
    }
    func stop() { stops += 1 }
    func emit(_ samples: [Float]) {
        samples.withUnsafeBufferPointer {
            if let beginning = $0.baseAddress { meter?.consume(beginning,count:$0.count) }
        }
    }
}

private struct SensorFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

extension DesktopChecks {
    func sensorTests() async throws {
        func check(_ valid: Bool, _ name: String) throws {
            if !valid { throw SensorFailure(message:name) }
        }
        var pointer = PassingPointer()
        try check(pointer.update(x:nil,span:1000,at:0) == nil,"away from strip")
        try check(pointer.update(x:0.24,span:1000,at:0.1) == nil,"enter without a swipe")
        try check(pointer.update(x:0.29,span:1000,at:0.17)?.direction == 1,"rightward wake")
        try check(pointer.update(x:0.18,span:1000,at:0.22)?.direction == -1,"reversing wake")
        try check(pointer.update(x:nil,span:1000,at:1.1) == nil,"wake expires off the strip")
        try check(pointer.update(x:0.72,span:1000,at:1.16) == nil,"reentry must not infer pointer travel")
        // Synthetic rectangles include a secondary display entirely left of
        // the menu-bar display and a Dock hidden on the bottom edge.
        let secondary = NSRect(x:-1600,y:-300,width:1600,height:1000)
        let layout = DisplayLayout(screen:secondary,visible:secondary,scale:2,id:32,settings:Preferences())
        func box(_ x: CGFloat, _ width: CGFloat, base: CGFloat = -296) -> CGRect {
            CGRect(x:secondary.minX+x,y:1440-(base+350),width:width,height:350)
        }
        let home = WindowSample.project([box(0,210),box(170,790),box(1000,520,base:114)],
                                        primaryTop:1440,onto:layout,roofs:true)
        try check(!home.fullScreen && home.obscured && home.roofs == [0.0...0.6],"negative display / roof union")
        let off = WindowSample.project([box(70,550)],primaryTop:1440,onto:layout,roofs:false)
        try check(off.roofs.isEmpty && off.obscured && !off.fullyCovered,"window-sensing opt-out")
        let edge = WindowSample.project([box(0,800,base:-300),box(801,799,base:-300)],
                                        primaryTop:1440,onto:layout,roofs:false)
        let complete = WindowSample.project([box(0,800,base:-300),box(800,800,base:-300)],
                                            primaryTop:1440,onto:layout,roofs:false)
        try check(!edge.fullyCovered && complete.fullyCovered && !complete.fullScreen &&
                  complete.roofs.isEmpty,"partial visibility, abutting windows and one visible column")
        let shifted = WindowSample.project([box(400,960)],primaryTop:1440,onto:layout,roofs:true)
        try check(shifted.gust(after:home) == 1 && home.gust(after:shifted) == -1 &&
                  home.gust(after:home) == 0,"signed window motion")
        let whole = NSRect(x:secondary.minX,y:1440-secondary.maxY,width:secondary.width,height:secondary.height)
        let full = WindowSample.project([whole],primaryTop:1440,onto:layout,roofs:false)
        try check(full.fullScreen && full.obscured,"full-screen suppression")
        var strip = Strip()
        let world = World.showcase(.electric)
        let extent = Viewport(artWidth:1600,sky:18)
        var input = SceneInput(time:3.8)
        input.showSun = false
        input.showMoon = false
        input.weather = .rain
        let exposed = strip.paint(world,in:extent,input:input)
        input.rainShadows = home.roofs
        let sheltered = strip.paint(world,in:extent,input:input)
        let rains = [Ink(0xff478ebb),0xff87c9df,0xff89dbeb]
        func drops(_ image: Raster, _ range: Range<Int>) -> Int {
            var n = 0
            for x in range { for y in 10..<40 where rains.contains(image.read(x,y)) { n += 1 } }
            return n
        }
        try check(drops(exposed,12..<945) > 40 && drops(sheltered,12..<945) == 0 &&
                  drops(sheltered,990..<1590) == drops(exposed,990..<1590),"rain shadow stayed local")

        var load = LoadSensor()
        var cpu = [UInt32.max-80,UInt32(512),UInt32(100),UInt32(90)]
        load.incorporate(cpu)
        for i in 1...13 {
            cpu[0] &+= i <= 3 ? 91 : 5
            cpu[Int(CPU_STATE_IDLE)] &+= i <= 3 ? 9 : 95
            load.incorporate(cpu)
            if i == 2 { try check(load.level == 0,"single load peak triggered") }
            if i == 3 { try check(abs(load.level-0.91)<0.001,"sustained load and counter wrap") }
        }
        try check(abs(load.level-0.05)<0.001,"rolling average expiry")
        var beat = EnergyFollower()
        for i in 1...15 { _ = beat.sample(dB:-45,at:Double(i)/15) }
        let high = beat.sample(dB:-5,at:1.04)
        let tail = beat.sample(dB:-90,at:2.04)
        try check(high > 0.85 && tail < 0.04,"beat onset and release")
        // Feed synthetic PCM only. Tests never create a hardware tap or
        // request permission to access the user's playback.
        let sound = host.audio
        let denied = SimulatedOutput()
        try check(sound.rhythm == .off,"default system audio off")
        sound.startRhythm(denied)
        try check(sound.rhythm == .requesting,"waiting for permission")
        denied.callback?(.unavailable)
        try check(denied.stops == 1 && sound.rhythm == .unavailable && sound.beat() == 0,"permission denied")
        let interrupted = SimulatedOutput()
        sound.startRhythm(interrupted)
        sound.stopRhythm()
        let active = SimulatedOutput()
        sound.startRhythm(active)
        interrupted.callback?(.active)
        interrupted.emit([0.5,-0.5])
        try check(interrupted.stops == 1 && interrupted.meter?.cancelled == true &&
                  interrupted.meter?.read() == nil && sound.rhythm == .requesting,"late permission callback")
        active.callback?(.active)
        let sampleTime = ProcessInfo.processInfo.systemUptime
        active.emit([.nan,.infinity])
        try check(active.meter?.read() == nil,"invalid audio")
        active.emit([0.125,-0.125])
        active.emit([0.5,-0.5])
        active.emit([0.25,-0.25])
        let measured = active.meter?.read() ?? 0
        try check(abs(measured+6.0206) < 0.001 && active.meter?.read() == nil,"peak energy, single read")
        let sine = (0..<800).map { Float(sin(Double($0)*Double.pi/400)) }
        active.emit(sine)
        try check(sound.beat(at:sampleTime) > 0.85 && sound.beat(at:sampleTime+1) < 0.05,"beat from PCM")
        active.callback?(.outputChanged)
        try check(active.stops == 1 && sound.rhythm == .outputChanged && sound.beat() == 0,"output change")
        let silent = SimulatedOutput()
        sound.startRhythm(silent)
        silent.callback?(.active)
        silent.emit([0,0])
        _ = sound.beat(at:sampleTime+11)
        try check(silent.stops == 0 && sound.rhythm == .active,"silence is a valid block")
        _ = sound.beat(at:sampleTime+22)
        try check(silent.stops == 1 && sound.rhythm == .noSignal,"missing buffer timeout")
        let working = SimulatedOutput()
        sound.startRhythm(working)
        working.callback?(.active)
        let oldQuiet = host.prefs.quiet
        host.prefs.quiet = true
        try check(working.stops == 1 && sound.rhythm == .off,"work mode shuts down a source")
        host.prefs.quiet = oldQuiet
        report("PASS synthetic PCM only, denied access, cancellation, change of output, missing frames and work mode")
        // Decode all original sounds with the real system player without playing them.
        for era in Era.allCases {
            let clip = try AVAudioPlayer(data:Score.chime(era))
            try check(clip.numberOfChannels == 1 && clip.duration > 0.8 && !clip.isPlaying,"audio motif \(era)")
            for reply in [true,false] {
                let note = try AVAudioPlayer(data:Score.knock(era,reply:reply))
                try check(note.numberOfChannels == 1 && !note.isPlaying &&
                          abs(note.duration-(reply ? 0.42 : 0.21)) < 0.001,"watchman's song \(era)")
            }
        }
        for spell in Spell.allCases {
            let clip = try AVAudioPlayer(data:Score.spell(spell))
            try check(clip.duration > 0.1,"spell sound \(spell)")
        }
        for reply in [false,true] {
            let clip = try AVAudioPlayer(data:Score.radio(reply:reply))
            try check(clip.numberOfChannels == 1 && !clip.isPlaying &&
                      abs(clip.duration-(reply ? 1.55 : 1.82)) < 0.001,"radio exchange")
        }
        report("PASS windows, signed gusts, roof union, local rain shadow, CPU wrap and decay, music onset, 26 native audio clips")

        var time = Date(timeIntervalSince1970:79_200)
        let api = MockWeather()
        let feed = WeatherFeed(town:Town.list[0],clock:{time},fetch:{ request in try await api.response(request) })
        await feed.refreshIfNeeded()?.value
        try check(feed.latest?.weather == .rain && feed.latest?.solarHour(at:time) == 6,
                  "weather mapping and local sunrise")
        time.addTimeInterval(1199)
        try check(feed.refreshIfNeeded() == nil,"rate limit")
        time.addTimeInterval(1)
        await feed.refreshIfNeeded()?.value
        try check(feed.failed && feed.latest?.weather == .rain,"brief outage retains weather")
        time.addTimeInterval(6000)
        await feed.refreshIfNeeded()?.value
        try check(feed.failed && feed.latest == nil && feed.status.contains("切回模拟"),"bad data expires to simulation")
        time.addTimeInterval(1200)
        await feed.refreshIfNeeded()?.value
        try check(!feed.failed && feed.latest != nil,"recovery on the next scheduled update")
        time.addTimeInterval(-5000)
        try check(feed.latest == nil,"clock rollback invalidates cache")
        feed.stop()
        let blocked = WeatherFeed(town:Town.list[0],fetch:{ _ in
            try await Task.sleep(for:.seconds(5))
            return Data()
        })
        let pending = blocked.refreshIfNeeded()
        blocked.stop()
        await pending?.value
        try check(blocked.latest == nil && !blocked.failed,"stop cancels an in-flight download")
        report("PASS offline weather, 20-minute refresh, clock rollback, cache expiry at 2 h, reconnection and cancellation")
        if host.options.has("weather-check") {
            let live = WeatherFeed(town:Town.list[0])
            await live.refreshIfNeeded()?.value
            guard let reading = live.latest else { throw SensorFailure(message:"Live weather unavailable: " + live.status) }
            report("PASS opt-in live city adapter, weather code \(reading.current.weather_code), solar table \(reading.daily != nil)")
            live.stop()
        }
    }
}
