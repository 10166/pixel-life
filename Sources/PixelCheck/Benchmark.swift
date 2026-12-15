import Foundation
import PixelArt
import WorldCore
import Darwin

@discardableResult func benchmark(_ frames: Int, era: Era, width: Double = 2560, publish: Bool = true,
                                  reuse: Bool = true, verbose: Bool = true) -> (ms:Double,hash:Ink) {
    var world = World.showcase(era)
    let view = Viewport(width:width,band:20)
    var scene = Strip(reuseScenery:reuse)
    var checksum: UInt32 = 0
    let start = clock()
    let timer = ContinuousClock.now
    for n in 0..<frames {
        let t = Double(n)/15
        if n%3 == 0 { world.step() }
        var input = SceneInput(time:t,light:Light(hour:10+t/20))
        input.trainTime = t
        let frame = scene.paint(world,in:view,input:input)
        if publish {
            autoreleasepool {
                let bitmap = frame.image()
                checksum &+= UInt32(bitmap.width)
            }
        }
        checksum &+= frame.read(n % view.width,3)
    }
    let seconds = Double(clock()-start)/Double(CLOCKS_PER_SEC)
    let duration = timer.duration(to:.now)
    let ms = seconds*1000/Double(frames)
    if verbose {
        print("\(era.title) n=\(frames) points=\(width) time=\(duration) cpu \(String(format:"%.4f",ms)) ms/frame = \(String(format:"%.2f",ms*1.5))% @15fps hash=\(checksum)")
    }
    return (ms,checksum)
}

/// Compare warm and direct compositing in one process. Alternate the order
/// to distribute warm-up and power-state changes evenly between both paths.
func compareScenery(_ frames: Int) throws {
    func median(_ samples: [Double]) -> Double {
        let s = samples.sorted()
        return (s[1]+s[2])/2
    }
    print("2560 pt · 20 pt · 每轮 \(frames) 帧，四轮 CPU 时间中位数，单位 µs/帧")
    for era in Era.allCases {
        var direct = [Double](), warm = [Double]()
        for pass in 0..<4 {
            let a = benchmark(frames,era:era,publish:false,reuse:pass%2 == 1,verbose:false)
            let b = benchmark(frames,era:era,publish:false,reuse:pass%2 == 0,verbose:false)
            try check(a.hash == b.hash,"scenery hash mismatch in \(era.title)")
            direct.append(pass%2 == 0 ? a.ms : b.ms)
            warm.append(pass%2 == 0 ? b.ms : a.ms)
        }
        let old = median(direct), new = median(warm)
        print(era.title + String(format:"   %.2f → %.2f   %+.2f%%",old*1000,new*1000,100*(new-old)/max(1e-9,old)))
    }
}

func benchmarkContrast(_ frames: Int, band: Int) {
    var scene = Strip()
    let world = World.showcase(.electric,population:48)
    let view = Viewport(width:2560,band:band)
    var input = SceneInput(time:5,light:Light(hour:10))
    input.groundOnly = true
    input.weather = .rain
    let raw = scene.paint(world,in:view,input:input)
    var checksum: Ink = 0
    let start = clock()
    for i in 0..<frames {
        let frame = raw.emphasized(width:5120,height:2*band)
        checksum &+= frame.read(i*71%5120,i%band)
    }
    let ms = 1000*Double(clock()-start)/(Double(CLOCKS_PER_SEC)*Double(frames))
    print("增强轮廓 \(band) pt @2×  \(String(format:"%.4f",ms)) ms/frame hash=\(checksum)")
}
