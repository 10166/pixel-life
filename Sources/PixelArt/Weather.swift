import Foundation
import WorldCore

extension Raster {
    mutating func weatherAndSpells(_ world: World, _ s: SceneInput, _ weather: Weather, phase: Int) {
        let w = width
        let route = Corridor(width:w)
        let t = s.reduced ? 1.2 : s.time
        let wind = world.windTicks > 0 ? world.windDirection * 3 : s.wind
        for tile in world.tiles {
            let lo = tile.id * w/24, hi = (tile.id+1) * w/24, x = (hi+lo)/2
            if !s.intersects(x,margin:(hi-lo)/2+16) { continue }
            let shower = tile.rain > 0 || s.spells.contains { echo in
                echo.cast.spell == .rain && echo.isVisible(at:s.time) && echo.cast.range.contains(tile.id)
            }
            if weather.isWet || weather == .snow || shower {
                let snow = weather == .snow && !shower
                let density = weather == .storm || shower ? 5 : (snow ? 15 : 11)
                let count = (hi-lo) / density
                for i in 0..<count {
                    let n = fleck(i+tile.id*311)
                    let speed = snow ? 10+n%6 : 65+n%32
                    let y = (39 - (Int(t*Double(speed)) + n) % 34)
                    let shift = snow ? Int(4*sin(t+Double(i))) : y*(1+wind)/5
                    let u = lo + (n+shift+512) % (hi-lo)
                    if !s.rainShadows.isEmpty && s.rainShadows.contains(where: { $0.contains(Double(u)/Double(w)) }) { continue }
                    if snow {
                        rect(u,y,1+i%2,1,i%3 == 0 ? 0x9dc5d6 : 0xe7f8ff)
                    } else if y < 10 {
                        rect(u,y-3,2,1,0x89dbeb)
                    } else {
                        line(u,y,u+1,y-3, i%3 == 1 ? 0x478ebb : 0x87c9df)
                    }
                }
            }
            if (weather == .wind || wind != 0) && tile.id % 3 == 0 {
                let v = Int(t*50) % (hi-lo)
                let px = wind < 0 ? hi-v : lo+v
                let y = 14 + Int(6*sin(t*2 + Double(tile.id)))
                rect(px, y, 3, 1, P.lime)
                dot(px+1,y+1,P.gold)
                line(x,6,x+(wind<0 ? -4 : 4),10,P.leaf)
            }
            if tile.moisture >= 95 && !tile.ground.water {
                rect(x-10,3,21,2,0x3195a9)
                rect(x-4+phase%8,4,6,1,0x88e6de)
            }
            if tile.fire > 0 {
                for i in -2...2 {
                    let high = 5+(phase+i+6)%8
                    let y = 10
                    rect(x+i*3,y,3,high,0xeb562e)
                    rect(x+i*3+1,y,2,high/2,0xffce46)
                    blob(x+i*2+phase%5,y+high+5,2,2,0x777483)
                }
            }
            if tile.shield > 0 {
                for k in 0...18 {
                    let a = Double(k)*Double.pi/18
                    let u = x+Int(cos(a)*Double(min(31,(hi-lo)/2)))
                    let y = 5+Int(sin(a)*31)
                    rect(u,y,2,1,k%3 == 0 ? 0xf7ffff : 0x76f5de)
                }
            }
            if let custom = tile.custom, world.disaster == nil && !tile.ground.water {
                let u = route.center(tile.id) + min(18,(hi-lo)/3)
                marker(custom,at:u,phase:phase)
            }
        }
        if !s.rainShadows.isEmpty {
            for span in s.rainShadows {
                let left = Int(Double(w)*span.lowerBound)
                let right = Int(Double(w)*span.upperBound)
                // Droplets collect at the two exposed eaves, never behind
                // a window. There is no artificial roof or sky rectangle.
                for (x,direction) in [(left-2,-1),(right+1,1)] {
                    let tile = World.tile(at:Double(x)/Double(w))
                    let wet = weather.isWet || world.tiles[tile].rain > 0 ||
                        s.spells.contains { $0.cast.spell == .rain && $0.cast.range.contains(tile) && $0.isVisible(at:s.time) }
                    guard wet else { continue }
                    for k in 0...2 {
                        let fall = (Int(t*55)+k*10+tile)%32
                        let u = x+direction*(fall/12+k%2)
                        rect(u,36-fall,1,3,0x8adff0)
                        if fall > 28 { rect(u-2,4,5,1,0x99eef1) }
                    }
                }
                if s.closeUp && right-left > 30 && world.disaster == nil && !weather.isWet && s.wind == 0 {
                    let u = right-8
                    let y = 33
                    line(u-6,y+1,u-2,y,P.slate)
                    blob(u,y+1,3,2,P.dark)
                    rect(u-1,y,4,2,P.pale)
                    rect(u+2,y+2,3,3,P.dark)
                    dot(u+3,y+3,P.snow)
                    rect(u+5,y+2,2,1,P.gold)
                    rect(u,y-2,1,2,P.wood)
                    rect(u+2,y-2,1,2,P.wood)
                    rect(u-2,y-3,7,1,P.slate)
                }
            }
        }
        if let highlight = s.highlight {
            let x0 = Int(Double(w)*highlight.lowerBound), x1 = Int(Double(w)*highlight.upperBound)
            rect(x0,1,max(1,x1-x0),2,s.highlightColor)
            for dx in [x0,x1-1] { rect(dx,1,2,8,s.highlightColor) }
            let u = (x0+x1)/2
            for j in 0..<4 { rect(u-j,31+j,2*j+1,1,s.highlightColor) }
            if s.charge > 0 {
                rect(u-17,25,35,4,P.edge)
                rect(u-16,26,Int(min(1,s.charge)*33),2,s.charge >= 1 ? 0xff432a : 0xffbc4e)
            }
        }
        if !s.stroke.isEmpty {
            for (i,point) in s.stroke.enumerated() {
                let u = Int(point.x*Double(w))
                let y = 3+Int(point.y*34)
                rect(u,y,i%5==0 ? 3 : 2,2,i%5==0 ? 0xffffe2 : s.highlightColor)
            }
        }
        if let flash = s.flash {
            let u = Int(Double(w)*flash)
            for dx in -24...24 {
                for y in 2..<39 {
                    let color = read(u+dx,y)
                    if color != 0 { dot(u+dx,y,color.mixed(0xffeea3,130-abs(dx)*5)) }
                }
            }
        }
    }
}
