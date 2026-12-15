import Foundation

public struct TracePoint: Sendable, Equatable {
    public let x: Double
    public let y: Double
    public init(_ x: Double, _ y: Double) { self.x = x; self.y = y }
    func distance(_ other: TracePoint) -> Double {
        hypot(x - other.x,y - other.y)
    }
}

public enum Gesture {
    public static func resample(_ path: [TracePoint], count: Int = 32) -> [TracePoint] {
        guard path.count > 1, count >= 2 else { return path }
        var lengths = [0.0]
        for i in 1..<path.count {
            lengths.append(lengths[i-1] + path[i-1].distance(path[i]))
        }
        let length = lengths.last!
        guard length > 0 else { return [path[0]] }
        var j = 1
        return (0..<count).map { i in
            let offset = Double(i) * length / Double(count-1)
            while j < path.count-1 && lengths[j] < offset { j += 1 }
            let t = (offset-lengths[j-1])/max(0.00001,lengths[j]-lengths[j-1])
            return TracePoint(path[j-1].x * (1-t) + path[j].x * t,
                              path[j-1].y * (1-t) + path[j].y * t)
        }
    }

    /// A trace can never produce a meteor. That needs explicit selection and a hold.
    public static func interpret(_ path: [TracePoint]) -> Spell? {
        let samples = resample(path)
        guard let start = samples.first, let end = samples.last, samples.count > 2 else { return nil }
        let xs = samples.map(\.x), ys = samples.map(\.y)
        let w = xs.max()! - xs.min()!, h = ys.max()! - ys.min()!
        guard max(w,h) >= 18 else { return nil }
        if w > 18 && h < w*0.22 { return .rain }
        if min(w,h) > 14 && start.distance(end) < 0.28*max(w,h) {
            var area = 0.0
            for i in samples.indices {
                let j = (i+1)%samples.count
                area += xs[i]*ys[j] - xs[j]*ys[i]
            }
            return abs(area) > 0.80*w*h ? .rain : nil
        }
        if abs(start.x-end.x) > w*0.8 && abs(start.y-end.y) < h*0.33 &&
            samples[16].y - max(start.y,end.y) > h*0.6 { return .shield }
        var turns = 0, previous = 0
        for j in stride(from:3, to:samples.count, by:3) {
            let dx = samples[j].x-samples[j-3].x
            guard abs(dx) > w*0.05 else { continue }
            let sign = dx > 0 ? 1 : -1
            if previous != 0 && previous != sign { turns += 1 }
            previous = sign
        }
        if turns >= 2 && abs(start.y-end.y) > h*0.45 { return .bolt }
        return nil
    }
}
