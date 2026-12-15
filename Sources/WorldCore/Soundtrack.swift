import Foundation

/// Original two-note motif. Generate short mono PCM clips on demand, without
/// requiring sample libraries, recording permission or an active audio input.
public enum Score {
    public static let rate = 24_000
    public static let motif: [Double] = [987.77, 1318.51]
    public static func chime(_ era: Era, alternative: Bool = false) -> Data {
        let octave: Double = [1.0,1.0,0.5,0.5,1.0,1.0][era.rawValue]
        let gap = [0.17,0.22,0.35,0.30,0.25,0.28][era.rawValue]
        let tail = [0.36,0.47,0.71,0.32,0.34,0.52][era.rawValue]
        var rng = Dice(seed:125)
        var low = 0.0
        return wave(duration: gap + tail*2.8) { time in
            if alternative {
                low = low * 0.965 + Double(rng.pick(2001)-1000)/1000*0.035
                return low * sin(min(1,time/(gap+tail*2.8)) * .pi) * 0.6
            }
            var value = 0.0
            for (idx,f) in motif.enumerated() {
                let t = time-Double(idx)*gap
                if t < 0 { continue }
                let x = t * 2 * Double.pi * f * octave
                let attack = min(1,t*(era == .steam ? 28 : 190))
                let amplitude = attack * exp(-t*2.4/tail)
                let harmonics: Double
                switch era {
                case .steam:
                    let whistle = x + 0.8*sin(t*24)
                    harmonics = 0.7*sin(whistle) + 0.3*sin(whistle*1.48)
                case .orbital:
                    harmonics = sin(x) + 0.21*sin(x*2.03) + 0.17*sin(x*0.501)
                case .electric:
                    harmonics = sin(x) + 0.18*sin(x*2.04)
                default:
                    harmonics = sin(x) + 0.35*sin(x*2.09) + 0.21*sin(x*3.72)*exp(-t*12)
                }
                value += amplitude*harmonics
            }
            return value * 0.21
        }
    }

    /// Dry wood for the count-in, an open fifth for the human part.
    public static func knock(_ era: Era, reply: Bool) -> Data {
        let frequency = [246.94,329.63,293.66,220.0,392.0,493.88][era.rawValue] * (reply ? 1.5 : 1)
        let tail = reply ? 9.0 : 20.0
        return wave(duration:reply ? 0.42 : 0.21) { t in
            let x = 2*Double.pi*frequency*t
            let body = sin(x)+0.31*sin(2.01*x)+0.25*sin(3.14*x)*exp(-t*63)
            return body*exp(-t*tail)*min(1,t*700)*0.7
        }
    }

    public static func spell(_ spell: Spell) -> Data {
        var rng = Dice(seed:23)
        var low = 0.0
        let duration = spell == .meteor ? 1.3 : 0.71
        return wave(duration:duration) { t in
            let noise = Double(rng.pick(2001) - 1000) * 0.001
            low = low*0.902 + noise*0.098
            let envelope = min(1,t*60) * exp(-5*t/duration)
            switch spell {
            case .bolt: return (noise*exp(-t*19)+low*1.7)*envelope*0.19
            case .meteor: return (sin(2*Double.pi*(100-t*32)*t)+low*2.5)*envelope*0.23
            case .wind: return low*0.44*envelope
            case .rain: return (noise*0.6 + sin(t*8537)*pow(sin(t*20),20))*0.10*envelope
            case .shield, .grow: return sin(2*Double.pi*t*(440+t*850))*envelope*0.13
            }
        }
    }

    /// A little rain on the receiver, followed by the valley's two notes.
    /// The answer adds a lower, distant third note. No recording or input tap.
    public static func radio(reply: Bool) -> Data {
        var noise = Dice(seed:reply ? 979 : 197)
        var low = 0.0
        let length = reply ? 1.55 : 1.82
        let notes: [(Double,Double)] = reply ?
            [(0.08,motif[1]*0.5),(0.33,motif[0]*0.5),(0.72,329.63)] :
            [(0.38,motif[0]*0.5),(0.69,motif[1]*0.5)]
        return wave(duration:length) { t in
            let raw = Double(noise.pick(2_001)-1_000)/1_000
            low = low*0.78 + raw*0.22
            let envelope = min(1,t*28)*min(1,(length-t)*8)
            var sound = (raw-low) * (reply ? 0.012 : (0.03+0.026*cos(t*18))) + low*0.085
            for (onset,pitch) in notes where t >= onset {
                let x = t-onset
                let phase = x*pitch*2*Double.pi + 0.08*sin(x*23)
                let tone = sin(phase)+0.16*sin(phase*2.003)+0.07*sin(phase*3.1)
                sound += 0.17*tone*min(1,x*90)*exp(-x*4)
            }
            return envelope*sound
        }
    }

    private static func wave(duration: Double, sample: (Double) -> Double) -> Data {
        let count = Int(duration*Double(rate))
        var data = Data(capacity:44+count*2)
        func add(_ string: String) { data.append(contentsOf:string.utf8) }
        func number<T: FixedWidthInteger>(_ value: T) {
            var little = value.littleEndian
            withUnsafeBytes(of:&little) { data.append(contentsOf:$0) }
        }
        add("RIFF")
        number(UInt32(36+count*2))
        add("WAVEfmt ")
        number(UInt32(16))
        number(UInt16(1))
        number(UInt16(1))
        number(UInt32(rate))
        number(UInt32(rate*2))
        number(UInt16(2))
        number(UInt16(16))
        add("data")
        number(UInt32(count*2))
        for i in 0..<count {
            let level = sample(Double(i)/Double(rate))
            number(Int16(max(-1,min(1,level))*32767))
        }
        return data
    }
}
