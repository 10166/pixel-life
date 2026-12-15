import Foundation
import WorldCore

extension Raster {
    /// Small work cycles that appear between two era changes. Nothing here can
    /// draw yesterday's machines in a district already converted to a new era.
    mutating func crafts(_ world: World, _ scene: SceneInput, _ weather: Weather, phase: Int) {
        let path = Corridor(width:width)
        let span = width/24
        let known = world.economy.known
        func light(_ x: Int) -> Sunlight {
            Sunlight(hour:scene.uniformNoon ? 12 : scene.light.local(at:Double(x)/Double(width)),weather:weather)
        }
        let space = min(45,span/2-2)
        let n = phase%12
        switch world.era {
        case .camp:
            guard known.contains(.knots) else { break }
            let u = path.center(world.economy.campTile)+min(25,space)
            let color = light(u)
            rect(u,5,2,14,color.color(P.wood))
            rect(u-1,17,5,2,color.color(P.gold))
            line(u+2,16,u+14,12,color.color(P.canvas))
            for j in 0...5 {
                rect(u+3+j*2,15-j/2,1,2,color.color(j==n/2 ? P.lamp : P.cedar))
            }
            rect(u+14,5,2,10,color.color(P.bark))
        case .village:
            if known.contains(.stores) {
                let u = path.center(12)+min(25,space), color = light(u)
                for j in 0..<3 {
                    let x = u+j*6, h = 3+min(4,world.food/30+j%2)
                    blob(x,5+h/2,4,h/2+1,color.color(P.wood))
                    rect(x-3,6,6,h-1,color.color(P.canvas))
                    rect(x-1,5+h,3,2,color.color(P.honey))
                    rect(x-3,5+h/2,6,1,color.color(P.brick))
                }
            }
            if known.contains(.wheel) {
                let u = path.center(5)-min(space,22)
                let color = light(u)
                rect(u-1,5,3,11,color.color(P.bark))
                circle(u,15,6,color.color(P.wood))
                circle(u,15,5,color.color(P.dark))
                for j in 0...5 {
                    let p = orbit(u,15,5,Double(j)*Double.pi/3+Double(n)*Double.pi/18)
                    line(u,15,p.0,p.1,color.color(P.cedar))
                }
                dot(u,15,color.color(P.lamp))
                let y = abs(n-6)
                rect(u+6,8+y,1,9-y,color.color(P.canvas))
                box(u+3,5+y,7,5,color.color(P.gold),color.color(P.bark))
            }
            if known.contains(.script) {
                let u = path.center(14)+min(space,27)
                let color = light(u)
                rect(u-2,4,2,11,color.color(P.wood))
                box(u-7,10,13,9,color.color(P.canvas),color.color(P.bark))
                for j in 0...2 {
                    rect(u-5,16-2*j,min(8,1+(n+j*3)%12),1,color.color(P.wood))
                }
            }
        case .kingdom:
            if known.contains(.smelting) {
                let u = path.center(17)-min(space,39), color = light(u)
                box(u-7,4,15,12,color.color(P.brick),color.color(P.bark))
                blob(u,9,4,4,color.color(P.dark))
                rect(u-3,6,7,4,P.coral)
                rect(u-2+n%3,6,3,3+n%5,color.color(P.fire))
                rect(u-8,15,17,2,color.color(P.slate))
                rect(u+2,17,3,5,color.color(P.iron))
                for j in 0...3 {
                    let q = (n+j*3)%12
                    dot(u+2+q/3+j%2,22+q,color.color(j%2 == 0 ? P.fire : P.coral))
                }
            }
            if known.contains(.press) {
                let u = path.center(12) + min(space,28), color = light(u)
                box(u-9,5,18,5,color.color(P.wood),color.color(P.bark))
                rect(u-8,9,3,11,color.color(P.bark))
                rect(u+6,9,3,11,color.color(P.bark))
                rect(u-9,19,19,2,color.color(P.cedar))
                let dy = abs(n-6)
                rect(u-1,11+dy,3,13-dy,color.color(P.slate))
                rect(u-5,11+dy,11,2,color.color(P.iron))
                rect(u-5+n/2,10,11,1,color.color(P.snow))
                if n > 5 { rect(u-2+n/2,10,6,1,color.color(P.edge)) }
            }
        case .steam:
            if known.contains(.electricity) {
                for j in stride(from:9,to:20,by:2) {
                    let u = j*width/24+12, color = light(u)
                    rect(u,5,2,18,color.color(P.wood))
                    rect(u-4,19,10,2,color.color(P.iron))
                    for dx in [-3,0,3] {
                        rect(u+dx,21,2,2,color.color((n+j)%7 == 0 ? P.signal : P.ice))
                    }
                    box(u+3,16,4,4,color.color(P.lamp),color.color(P.slate))
                }
            }
            if known.contains(.schools) {
                let u = path.center(13)-space, color = light(u)
                rect(u-6,5,2,8,color.color(P.wood))
                rect(u+6,5,2,8,color.color(P.wood))
                box(u-9,11,19,11,color.color(0x305d57),color.color(P.wood))
                for j in 0...2 {
                    rect(u-6,18-j*2,3+j+n%3,1,color.color(P.snow))
                    dot(u+3,18-j*2,color.color(P.gold))
                }
                place(.person(era:.steam,pose:.looking,phase:n,job:.learn,variant:4,child:true,
                              close:scene.closeUp,homeland:world.homeland),u-12,5,color)
            }
        case .electric:
            if known.contains(.astronomy) {
                let u = path.center(20)-min(28,space)
                let color = light(u)
                for dx in [-5,5] { line(u+dx,4,u,14,color.color(P.slate)) }
                let high = 17+abs(6-phase%12)/2
                for j in 0...3 { line(u-4,10+j,u+8,high+j,color.color(j%2 == 0 ? P.iron : P.ice)) }
                rect(u+8,high,3,5,color.color(P.aqua))
                dot(u-5,11,color.color(P.red))
            }
            if known.contains(.computation) {
                let u = path.center(17)+min(space,29), color = light(u)
                box(u-6,4,13,17,color.color(P.dark),color.color(P.slate))
                rect(u-5,19,11,1,color.color(P.pale))
                for row in 0...3 {
                    for col in 0...4 {
                        let activity = (row*7+col+phase*(1+Int(scene.load*2)))%7
                        dot(u-4+col*2,6+row*3,color.color(activity < 2 ? P.signal : (activity < 5 ? P.glass : P.lamp)))
                    }
                }
            }
        case .orbital:
            let u = path.center(21)+min(space,33), color = light(u)
            let amount = world.hasLaunched || world.launchReady ? 6 : Int(6*world.economy.progress)
            rect(u-2,4,5,22,color.color(P.plum))
            for j in 0..<6 {
                rect(u-1,6+3*j,3,2,color.color(j < amount ? P.signal : (j == amount && n < 6 ? P.lamp : P.slate)))
            }
        }
        if world.economy.protected {
            let tile = world.conductorTile
            let u = LightningAnchor(world,width:width,tile:tile).x
            var rod = Raster(width:26,height:35)
            rod.conductor(world.era,phase:phase)
            place(rod,u,5,light(u),snow:true)
        }
    }

    private mutating func conductor(_ era: Era, phase: Int) {
        let u = width/2
        switch era {
        case .camp, .village:
            rect(u-1,0,3,20,P.bark)
            line(u-6,19,u,12,P.cedar)
            line(u+6,21,u,15,P.bark)
            rect(u-1,18,2,6,P.cedar)
            rect(u-5,8,10,2,P.gold)
            rect(u+2,5,2,3,P.red)
            if era == .village { flag(u,18,color:P.gold,phase:phase) }
        case .kingdom:
            box(u-6,0,13,21,P.wood,P.bark)
            rect(u-3,8,7,11,P.window)
            rect(u,8,1,12,P.cedar)
            eaves(u,20,10,4,jade:true)
            rect(u,26,1,6,P.gold)
            dot(u,32,P.lamp)
        case .steam:
            for dx in [-1,1] { line(u,25,u+dx*6,0,P.slate) }
            for j in 0...4 { line(u-5+j,j*4,u+5-j,4+j*4,P.iron) }
            rect(u-1,17,3,11,P.iron)
            trim(u-4,26,9,P.gold)
            rect(u,27,1,7,P.coral)
        case .electric:
            rect(u-1,0,3,23,P.slate)
            rect(u,1,1,28,P.pale)
            rect(u-4,21,9,3,P.iron)
            for j in [23,25,27] { rect(u-2,j,5,1,P.aqua) }
            rect(u,27,1,7,P.pale)
            dot(u,34,P.signal)
        case .orbital:
            rect(u-1,0,3,34,P.ice)
            module(u-6,0,13,13)
            for j in 0...3 {
                let w = 11-j*2
                rect(u-w/2,15+4*j,w,2,P.plum)
                rect(u-w/2,16+4*j,w,1,phase%4 == j ? P.signal : P.neon)
            }
            dot(u,34,P.red)
        }
    }
}
