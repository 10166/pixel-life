import AppKit
import WorldCore
import PixelArt
import Darwin

/// No window names or images enter the game. Convert upper-left Quartz coordinates
/// to the AppKit global frame using the primary screen, even on negative displays.
struct WindowSample {
    var obscured = false
    var fullScreen = false
    var fullyCovered = false
    var roofs: [ClosedRange<Double>] = []

    @MainActor static func read(_ layout: DisplayLayout, roofs: Bool) -> WindowSample {
        guard let primary = NSScreen.screens.first,
              let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String:Any]] else { return WindowSample() }
        let mine = ProcessInfo.processInfo.processIdentifier
        var boxes: [CGRect] = []
        for info in list {
            guard info[kCGWindowLayer as String] as? Int == 0,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32, pid != mine,
                  let raw = info[kCGWindowBounds as String] as? [String: Any],
                  let box = CGRect(dictionaryRepresentation:raw as CFDictionary),
                  box.width > 25 && box.height > 25 else { continue }
            if let alpha = info[kCGWindowAlpha as String] as? Double, alpha <= 0.01 { continue }
            boxes.append(box)
        }
        return project(boxes,primaryTop:primary.frame.maxY,onto:layout,roofs:roofs)
    }

    static func project(_ rectangles: [CGRect], primaryTop: CGFloat,
                        onto layout: DisplayLayout, roofs: Bool) -> WindowSample {
        var result = WindowSample()
        var columns: [ClosedRange<CGFloat>] = []
        for box in rectangles {
            let rect = NSRect(x:box.minX, y:primaryTop-box.maxY, width:box.width,height:box.height)
            if rect.contains(layout.screen.insetBy(dx:2,dy:2)) { result.fullScreen = true }
            if rect.intersects(layout.baseline) {
                result.obscured = true
                if rect.minY <= layout.world.minY && rect.maxY >= layout.world.maxY {
                    columns.append(rect.minX...rect.maxX)
                }
                if roofs {
                    let start = layout.fraction(NSPoint(x:rect.minX,y:0))
                    let end = layout.fraction(NSPoint(x:rect.maxX,y:0))
                    result.roofs.append(start...end)
                }
            }
        }
        // This flag only avoids painting when all columns are covered.
        // WindowServer does the actual clipping, including rounded corners,
        // shadows, spaces and motion between geometry samples.
        var right = layout.world.minX
        for band in columns.sorted(by:{ $0.lowerBound < $1.lowerBound }) {
            if band.lowerBound > right { break }
            right = max(right,band.upperBound)
        }
        result.fullyCovered = right >= layout.world.maxX
        if result.roofs.count > 1 {
            var united: [ClosedRange<Double>] = []
            for span in result.roofs.sorted(by:{ $0.lowerBound < $1.lowerBound }) {
                if let last = united.last, last.upperBound >= span.lowerBound {
                    united[united.count-1] = last.lowerBound...max(last.upperBound,span.upperBound)
                } else { united.append(span) }
            }
            result.roofs = united
        }
        return result
    }

    func gust(after previous: WindowSample) -> Int {
        guard !roofs.isEmpty, roofs.count == previous.roofs.count else { return 0 }
        let motion = zip(roofs,previous.roofs).map { pair in
            (pair.0.lowerBound + pair.0.upperBound - pair.1.lowerBound - pair.1.upperBound)/2
        }.max(by:{ abs($0) < abs($1) }) ?? 0
        return abs(motion) < 0.006 ? 0 : (motion < 0 ? -1 : 1)
    }
}

struct LoadSensor {
    private var previous: [UInt32] = []
    private var values: [Double] = []
    private(set) var level: Double = 0
    mutating func sample() {
        var stats = host_cpu_load_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        let host = mach_host_self()
        defer { mach_port_deallocate(mach_task_self_,host) }
        let status = withUnsafeMutablePointer(to:&stats) { ptr in
            ptr.withMemoryRebound(to:integer_t.self,capacity:capacity) {
                host_statistics(host,HOST_CPU_LOAD_INFO,$0,&count)
            }
        }
        guard status == KERN_SUCCESS else { return }
        let v = stats.cpu_ticks
        incorporate([v.0,v.1,v.2,v.3])
    }

    mutating func incorporate(_ ticks: [UInt32]) {
        guard ticks.count == 4 else { return }
        defer { previous = ticks }
        guard !previous.isEmpty else { return }
        let delta = zip(ticks,previous).map { Double($0 &- $1) }
        let total = delta.reduce(0,+)
        if total > 0 { values.append(1 - delta[Int(CPU_STATE_IDLE)]/total) }
        if values.count > 10 { values.removeFirst() }
        level = values.count >= 3 ? values.reduce(0,+)/Double(values.count) : 0
    }
}

struct PresentationPositions {
    var people: [Double] = []
    var flock: [Double] = []
    var dog: Double?
    private var epoch = 0
    mutating func advance(_ world: World, elapsed: Double) {
        if epoch != world.epoch { self = Self(); epoch = world.epoch }
        let count = world.people.count
        if people.count > count { people.removeLast(people.count - count) }
        if flock.count > world.flock.count { flock.removeLast(flock.count-world.flock.count) }
        for p in world.people {
            if p.id >= people.count { people.append(p.x); continue }
            let speed = (p.job == .hide ? 0.035 : 0.013) * elapsed
            let gap = p.x - people[p.id]
            people[p.id] += max(-speed,min(speed,gap))
        }
        if let helper = world.dog {
            let old = dog ?? helper.x
            let speed = (helper.task == .escorting ? 0.012 : 0.021)*elapsed
            dog = old + max(-speed,min(speed,helper.x-old))
        } else { dog = nil }
        for (i, sheep) in world.flock.enumerated() {
            if i >= flock.count { flock.append(sheep.x); continue }
            let speed = 0.010 * elapsed
            let gap = sheep.x - flock[i]
            flock[i] += max(-speed,min(speed,gap))
        }
    }
}

/// Keep only a coordinate local to the ground strip, for less than a second.
/// No global event taps, click handlers, recording or accessibility permission.
struct PassingPointer {
    private var last: (x:Double, time:Double)?
    private var gust: (x:Double, time:Double, direction:Int)?

    mutating func update(x: Double?, span: Double, at now: Double) -> PointerWake? {
        defer { last = x.map { ($0,now) } }
        if let x, let last {
            let elapsed = now-last.time
            let dx = (x-last.x)*span
            if elapsed>0 && elapsed<0.3 && abs(dx)>max(3,elapsed*105) && abs(dx)<min(340,span*0.42) {
                gust = (x,now,dx < 0 ? -1 : 1)
            }
        }
        if let gust, (0..<0.7).contains(now-gust.time) {
            return PointerWake(x:gust.x,direction:gust.direction,age:now-gust.time)
        }
        gust = nil
        return nil
    }
}
