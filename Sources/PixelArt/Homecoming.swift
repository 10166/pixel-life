import Foundation
import WorldCore

extension CeremonyFrame {
    /// Stand on the shore rather than on the animated water. The layout uses
    /// this anchor as well, so clicking the host still opens the right portrait.
    func gatheringCenter(width: Int) -> Int {
        let path = Corridor(width:width)
        switch tile {
        case World.fordTile: return path.riverStart
        case 22: return path.coast
        default: return path.center(tile)
        }
    }
}

extension Raster {
    mutating func hometown(_ event: CeremonyFrame, world: World, input: SceneInput, weather: Weather, t: Double) {
        let u = event.gatheringCenter(width:width)
        guard input.intersects(u,margin:width/12+52),
              let id = event.actor(in:world), world.people.indices.contains(id),
              let x = event.position(width:width,reduced:input.reduced) else { return }
        let clock = input.uniformNoon ? 12 : input.light.local(at:Double(u)/Double(width))
        let light = Sunlight(hour:clock,weather:weather)
        let person = world.people[id], phase = Int(t*10)
        let arriving = t<1.35, leaving = t>6.45
        let busy: Pose = world.homeland == .setouchi ? .looking : .working
        let stamp = Raster.person(era:world.era,pose:arriving || leaving ? .walking : busy,phase:phase,
                                  job:.play,variant:id,child:person.child,close:input.closeUp,
                                  night:light.lit,stage:person.stage,homeland:world.homeland)
        place(stamp,x,5,light,flip:leaving)
        let water = Corridor(width:width)
        switch world.homeland {
        case .jiangnan:
            let span = max(6,water.riverEnd-u-4)
            for i in 0...2 {
                let elapsed = t-1.26-Double(i)*1.05
                guard elapsed > -0.45 && elapsed < 4.5 else { continue }
                let distance = Int(Double(span)*max(0,elapsed/4.5))
                let px = elapsed<0 ? x+4 : u+2+distance
                let y = elapsed<0 ? 5+Int(-elapsed*10) : 3+Int((elapsed*3).rounded())%2
                rect(px-4,y,9,1,0xba483c)
                rect(px-3,y+1,7,2,0xff7980)
                rect(px-2,y+1,5,1,0xffbc65)
                rect(px-1,y+1,3,3,0xffdf71)
                dot(px,y+4,0xfff7bd)
                for d in [-1,1] {
                    dot(px+d*4,y+2,0xffb09e)
                    dot(px+d*2,y+3,0xffb09e)
                }
                if elapsed >= 0 {
                    rect(px-1,1,3,1,0xffb864)
                    rect(px+phase%2-1,0,2,1,0xe79565)
                    if i == 0 && elapsed>1 {
                        for j in 0..<(input.reduced ? 0 : 3) {
                            let dy = (phase+j*9)%21
                            dot(px-dy/3+j*3,10+dy,0xffe49a)
                        }
                    }
                }
            }
        case .setouchi:
            let hoist = min(1,max(0,min(t-0.4,7.38-t)/1.46))
            let h = 9+Int(hoist*26)
            rect(u,4,2,h-3,light.color(P.bark))
            rect(u,4,1,h-3,light.color(P.canvas))
            rect(u-2,h,6,2,light.color(P.gold))
            if h>13 { line(x+2,10,u,h-3,light.color(P.canvas)) }
            let wave = [0,1,1,2,2,1,1,0,0,-1,-1,-2,-2,-1,-1,0]
            for i in 0...2 {
                let y = h-5-i*8
                guard y>9 else { continue }
                let length = 25-i*5
                let color: Ink = [0x1f6788,0xee5445,0x359b94][i]
                let glint: Ink = [0x62c6de,0xff9964,0x91e0aa][i]
                line(u+1,y+1,u+5,y,light.color(P.canvas))
                for j in 0..<length {
                    let dx = u+4+j
                    let waveIndex = (phase+32-j/2+i*3)%16
                    let v = y+(j<4 ? 0 : wave[waveIndex])
                    let r = j<length/2 ? 3 : 2
                    let split = j>=length-3
                    if split {
                        rect(dx,v-3,1,2,light.color(color))
                        rect(dx,v+2,1,2,light.color(glint))
                    } else {
                        rect(dx,v-r,1,2*r+1,light.color(color))
                        rect(dx,v+r-1,1,2,light.color(glint))
                        if j==0 || j==6 { rect(dx,v-r,1,2*r+1,light.color(P.ice)) }
                        if j>6 && j%4 == 1 { rect(dx,v-1,1,2,light.color(P.canvas)) }
                    }
                }
                blob(u+7,y,1,1,light.color(P.snow))
                dot(u+7,y,P.edge)
            }
        case .pacific:
            let distance = min(width-u-8,138)
            guard distance>12 else { return }
            let goal = u+distance*4/5
            rect(goal,2,2,11,light.color(P.slate))
            rect(goal-2,2,6,2,Port.ember)
            rect(goal+1,10,5,3,P.gold)
            let winner = Int(world.seed%3+UInt64(world.day%3))%3
            for i in 0...2 {
                let p = max(0,(t-0.97-0.7*Double(i))/(i == winner ? 4.02-Double(i)*0.85 : 5.54))
                guard p>0 && p<1 else { continue }
                let dx = u+7+Int(Double(distance-8)*p)
                let y = 2+i%2+Int((p*10).rounded())%2
                let paint: Ink = [Port.ember,P.gold,Port.tide][i]
                rect(dx-5,y,11,2,light.color(P.wood))
                rect(dx-6,y+2,13,1,Port.white)
                rect(dx-1,y+2,1,13,light.color(P.bark))
                for j in 0..<10 {
                    let a = max(1,7-j*2/3)
                    rect(dx,y+4+j,a,1,light.color(j%6<2 ? P.snow : paint))
                    rect(dx-a+1,y+4+j,a-2,1,light.color(P.ice))
                }
                rect(dx,y+14,4,1,light.color(paint))
                rect(dx-9,y+1,3,1,0x96f2e6)
                if p>0.82 && i == winner { dot(goal+1,15+phase%3,0xffec87) }
            }
        }
    }
}
