import AppKit
import WorldCore
import PixelArt

private struct EffectFailure: LocalizedError {
    let message: String
    var errorDescription: String? { message }
}

extension DesktopChecks {
    func renderEffects() async throws {
        let folder = host.store.folder.appendingPathComponent("Effects")
        try FileManager.default.createDirectory(at:folder,withIntermediateDirectories:true)
        var settings = Preferences()
        let screen = NSRect(origin:host.layout.screen.origin,size:NSSize(width:1440,height:900))
        let usable = NSRect(x:screen.minX,y:screen.minY+76,width:screen.width,height:790)
        var settlement = World.showcase(.electric)
        for _ in 0..<3 { settlement.perform(Cast(.bolt,tile:12)) }
        for _ in 0..<36_000 where !settlement.economy.protected { settlement.step(override:.clear) }
        let stages: [(String,Spectacle,[Double])] = [
            ("bolt",.lightning(12),[0.08,0.17,0.265,0.36,0.64]),
            ("rocket",.launch,[0.2,0.68,1.4,1.83,2.62,3.23,3.73,4.23]),
            ("small",.meteor(Cast(.meteor,tile:3,held:0.35)),[0.43,1.1,1.35]),
            ("impact",.meteor(Cast(.meteor,tile:18,held:1.6)),[0.35,0.8,1.08,1.27,1.49,1.85])
        ]
        var count = 0
        for band in [20,28,36] {
            settings.band = band
            let layout = DisplayLayout(screen:screen,visible:usable,scale:2,id:host.layout.id,settings:settings)
            for (kind,action,steps) in stages {
                let strike = LightningAnchor(settlement,width:layout.viewport.width,tile:action.tile)
                let start = host.now
                let flight = Flight(action,start:start,layout:layout,invisible:true,strike:strike)
                defer { flight.dismiss() }
                guard flight.panel.ignoresMouseEvents, !flight.panel.canBecomeKey,
                      !flight.panel.canBecomeMain, layout.usable.contains(flight.panel.frame) else {
                    throw EffectFailure(message:"invalid transient window for \(kind)")
                }
                if case .lightning = action {
                    let tipX = layout.world.minX + layout.world.width*strike.fraction
                    let tipY = layout.world.minY + Double(strike.y)*Double(band)/40
                    guard abs(flight.strikePoint.x-tipX)<0.51 && abs(flight.strikePoint.y-tipY)<0.51,
                          flight.panel.frame.minY == layout.world.minY else {
                        throw EffectFailure(message:"the bolt does not meet the mast")
                    }
                }
                try await Task.sleep(for:.milliseconds(65))
                var prior: Data?
                var changed = 0
                for (i,age) in steps.enumerated() {
                    flight.update(at:start+age)
                    guard let image = flight.snapshot() else {
                        throw EffectFailure(message:"SpriteKit produced no texture for \(kind)")
                    }
                    let bytes = alphaCounts(image)
                    if bytes.filled == 0 || bytes.clear < image.width*image.height/2 {
                        throw EffectFailure(message:"Unexpected alpha \(kind) \(band) frame \(i) \(bytes)")
                    }
                    let rep = NSBitmapImageRep(cgImage:image)
                    guard let data = rep.representation(using:.png,properties:[:]) else { throw SaveFailure.invalid }
                    if data != prior { changed += 1 }
                    prior = data
                    try data.write(to:folder.appendingPathComponent("\(kind)-\(band)-\(i).png"))
                    count += 1
                }
                guard changed >= steps.count-1 else { throw EffectFailure(message:"Stale frames \(kind)") }
                report("FX \(kind) \(band) pt  frames=\(steps.count) area=\(flight.panel.frame.size) changed=\(changed)")
            }
        }
        report("PASS SpriteKit \(count) transparent frames, all three scales, effects stay inside the selected screen")
    }

    private func alphaCounts(_ frame: CGImage) -> (filled:Int,clear:Int) {
        var values = [UInt32](repeating:0,count:frame.width*frame.height)
        values.withUnsafeMutableBytes { memory in
            guard let graphics = CGContext(data:memory.baseAddress,width:frame.width,height:frame.height,
                                           bitsPerComponent:8,bytesPerRow:frame.width*4,space:CGColorSpaceCreateDeviceRGB(),
                                           bitmapInfo:CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue) else { return }
            graphics.draw(frame,in:CGRect(x:0,y:0,width:frame.width,height:frame.height))
        }
        let n = values.reduce(0) { $0 + ($1 >> 24 == 0 ? 0 : 1) }
        return (n,values.count-n)
    }
}
