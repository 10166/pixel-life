import Foundation
import WorldCore

/// Enlarged illustrations for the collection. Desktop keepsakes use their own
/// 8–14 pixel versions in Aftermath so they never become oversized scenery.
extension Raster {
    public static func keepsake(_ item: Keepsake) -> Raster {
        var r = Raster(width:44,height:36)
        let shadow: Ink = 0x28233b, metal: Ink = 0x476078
        let steel: Ink = 0x91b9c4, glint: Ink = 0xe8f3e4
        let brass: Ink = 0xcd763c, shine: Ink = 0xffca6b
        let clay: Ink = 0xb9523c, light: Ink = 0xf08e51
        let earth: Ink = 0x783a39, ink: Ink = 0x473242
        switch item {
        case .copper:
            // The missing corner is real negative space, even in silhouette.
            r.box(17,23,11,10,brass,earth)
            r.rect(20,26,5,4,ink)
            r.rect(19,31,6,1,shine)
            for y in 0..<21 {
                let x = 6+min(9,(y+2)/3), bite = y < 7 ? 7-y : 0
                r.rect(x,5+y,44-2*x-bite,1,earth)
                if y > 0 { r.rect(x+1,5+y,42-2*x-bite,1,brass) }
                if y > 4 {
                    r.rect(x+2,5+y,6,1,light)
                    r.rect(x+2,5+y,2,1,shine)
                }
                if y%8 == 2 { r.rect(x+1,5+y,42-2*x-bite,1,shine) }
            }
            r.rect(18,10,5,2,0x59af94)
            r.rect(24,12,5,3,0x367974)
            r.rect(22,13,4,3,0x7bd3a8)
            r.line(31,11,25,17,earth)
            r.line(25,17,26,20,earth)
        case .granaryJar, .clouds:
            r.blob(22,15,13,11,ink)
            r.blob(22,16,12,10,earth)
            r.blob(20,17,10,9,clay)
            r.blob(17,19,6,7,light)
            r.rect(15,6,15,4,clay)
            r.trim(14,4,16,brass,shadow:ink)
            r.box(15,22,15,6,brass,earth)
            r.box(13,26,19,4,light,earth)
            r.rect(16,29,12,2,earth)
            r.rect(17,30,9,1,ink)
            r.rect(14,28,10,1,shine)
            r.rect(13,18,2,4,P.canvas)
            if item == .granaryJar {
                for j in 0...6 {
                    let x = 13+j*3
                    r.line(x,12,x+1,17,earth)
                    r.line(x+1,13,x+2,17,shine)
                }
            } else {
                r.rect(11,13,22,6,P.sea)
                for u in [12,19,26] {
                    r.line(u,15,u+3,18,P.aqua)
                    r.rect(u+3,17,3,2,P.ice)
                    r.rect(u+5,15,1,2,P.ice)
                    r.rect(u+3,15,2,1,P.ice)
                }
                r.rect(12,12,20,1,shine)
                r.line(24,30,28,33,P.lime)
                r.line(24,30,21,33,P.aqua)
            }
        case .masonry:
            for y in 0..<14 {
                let chip = y < 8 ? (9-y)/2 : (y-6)/2
                r.rect(7,6+y,29-chip,1,earth)
                r.rect(8,7+y,22-chip,1,clay)
                r.rect(9,7+y,4,1,light)
            }
            for i in 0...7 {
                r.rect(8+i,20+i,23,1,brass)
                r.rect(9+i,20+i,18,1,light)
                r.rect(10+i,20+i,4,1,P.canvas)
            }
            r.line(24,26,19,20,earth)
            r.line(19,20,24,16,earth)
            r.line(24,16,21,11,earth)
            r.rect(15,9,4,2,0x723d36)
            r.rect(35,8,4,3,clay)
            r.rect(22,24,6,2,P.leaf)
            r.rect(27,25,5,2,P.lime)
        case .axle:
            for x in [11,31] {
                r.blob(x,18,9,12,shadow)
                r.blob(x-1,19,8,11,metal)
                r.blob(x,18,6,9,ink)
                r.line(x-6,24,x-2,29,steel)
                for d in stride(from:0,to:8,by:1) {
                    let (u,y) = r.orbit(x,18,8,Double(d)*Double.pi/4)
                    r.line(x,18,u,y,brass)
                }
            }
            r.box(9,14,25,8,metal,shadow)
            r.rect(11,19,21,2,steel)
            r.rect(14,20,6,1,glint)
            for i in [11,27] {
                r.box(i,12,5,12,brass,earth)
                r.rect(i+1,19,3,4,shine)
            }
        case .bridge:
            for dx in [14,20,26,30] {
                r.rect(dx,19,2,9,earth)
                r.line(dx,26,dx-4+dx%7,28+dx%5,brass)
            }
            for x in 10...32 {
                let h = 17+x%4+(x-9)/4
                r.rect(x,6,1,h-6,x<23 ? steel : metal)
                r.rect(x,h-2,1,2,glint)
            }
            r.box(6,4,32,6,metal,shadow)
            r.rect(8,8,21,1,steel)
            r.line(24,21,18,16,metal)
            r.line(18,16,21,13,metal)
            r.rect(25,10,5,2,P.pine)
            for i in [11,13,16] { r.line(i,7,i-2,10+i%4,P.lime) }
        case .pad:
            for sign in [-1,1] {
                let u = 22+sign*11
                r.box(u-2,8,5,18,metal,shadow)
                for j in 0...2 { r.line(u-2,9+j*5,u+2,14+j*5,steel) }
                r.rect(u-2,24,5,2,P.violet)
                r.rect(u-1,26,3,1,P.honey)
                r.line(u,20,u-sign*6,23,P.pale)
            }
            r.box(5,5,34,7,metal,shadow)
            r.rect(6,10,32,2,glint)
            for j in 0...3 { r.rect(9+j*8,7,3,2,P.dark) }
            r.rect(16,12,12,3,P.plum)
            r.rect(18,14,8,1,0x9bdeff)
            r.rect(22,26,1,7,P.ice)
            r.rect(19,29,7,1,P.ice)
            r.rect(21,28,3,3,P.snow)

        case .mooring:
            r.blob(19,14,14,10,shadow)
            r.blob(18,15,13,9,metal)
            r.blob(17,18,11,6,steel)
            r.rect(11,22,8,2,glint)
            r.blob(21,15,5,4,ink)
            for v in 0...2 {
                r.line(18,17+v,27,12+v,v == 2 ? P.canvas : brass)
                r.line(27,12+v,35,14+v,shine)
                r.line(35,14+v,39,9+v,v == 2 ? P.canvas : brass)
            }
            r.line(6,7,13,7,0x459aab)
            r.rect(11,5,13,1,P.aqua)
            r.rect(27,7,7,1,P.ice)
        case .blueThread:
            for i in -1...1 {
                r.line(8,5+i,25,27+i,earth)
                r.line(20,21+i,36,24+i,i == 1 ? light : P.wood)
            }
            r.blob(27,28,5,2,P.leaf)
            r.rect(29,29,5,1,P.lime)
            for i in 0...1 {
                let c: Ink = i == 0 ? 0x2b78cb : 0x79d8fe
                r.line(16,19+i,20,16+i,c)
                r.line(20,16+i,25,18+i,c)
                r.line(25,18+i,31,12+i,c)
                r.line(31,12+i,38,13+i,c)
                r.line(19+i,16,21+i,9,c)
            }
            r.rect(17,16,5,4,P.blue)
            r.rect(18,18,3,2,P.ice)
        case .gate:
            for x in [9,15,21,27,33] {
                r.box(x-2,6,5,19,brass,earth)
                r.rect(x-1,6,1,19,shine)
                r.line(x-2,24,x,28,earth)
                r.line(x+2,24,x,28,light)
                r.rect(x-1,24,3,3,light)
            }
            for y in [8,19] { r.box(7,y,29,4,light,earth) }
            for i in 0...2 { r.line(12,9+i,30,18+i,earth) }
            r.box(30,14,5,4,steel,ink)
            r.rect(6,5,3,3,P.leaf)
            r.rect(34,5,3,4,P.lime)
        case .lantern:
            r.box(8,5,28,4,brass,earth)
            r.box(13,9,18,4,shine,earth)
            r.box(16,12,12,7,brass,earth)
            r.blob(22,21,10,7,earth)
            r.blob(22,22,9,6,light)
            r.blob(22,23,7,5,shine)
            r.rect(12,20,20,2,earth)
            r.rect(13,21,18,1,glint)
            r.line(20,25,23,29,P.dark)
            r.line(23,29,27,30,P.dark)
            r.rect(26,29,3,2,P.coral)
            r.rect(24,27,1,2,P.honey)
        case .vane:
            r.box(19,5,5,24,steel,metal)
            r.box(14,4,15,4,metal,shadow)
            r.rect(5,21,32,2,brass)
            for i in 0...6 {
                r.rect(30+i,15+i,2,15-2*i,i%2 == 0 ? shine : light)
            }
            for i in 0...2 {
                let x = 6+i*3
                r.line(x,21,x-3,26,P.coral)
                r.line(x,22,x-3,17,clay)
            }
            r.blob(21,22,4,4,earth)
            r.blob(21,22,3,3,shine)
            r.blob(21,29,2,2,P.honey)
            r.line(24,14,32,17,P.aqua)
        case .shade:
            r.box(16,25,12,6,brass,earth)
            r.rect(18,27,8,3,metal)
            for i in 0...17 {
                let x = 7+i/3
                r.rect(x,7+i,44-2*x,1,earth)
                r.rect(x+1,7+i,39-2*x,1,brass)
                r.rect(x+3,7+i,3,1,shine)
            }
            r.box(6,5,32,5,brass,earth)
            r.rect(8,7,28,1,light)
            for x in [15,22,29] {
                r.blob(x,16,3,4,ink)
                r.blob(x,16,2,3,0x274355)
                r.rect(x-1,14,3,1,P.aqua)
            }
            r.trim(11,23,22,P.canvas)
        case .tracks:
            r.blob(22,16,17,11,earth)
            r.blob(22,18,17,10,brass)
            for i in 0...15 {
                let length = i/2
                let a = 11+length
                r.rect(a,10+i,22-length,1,light)
                for dx in [2,13] {
                    r.rect(a+dx,10+i,3,1,earth)
                    r.dot(a+dx+3,10+i,shine)
                }
            }
            r.rect(11,9,4,2,clay)
            r.rect(21,16,3,2,shine)
            for j in 0..<4 { r.line(32,9,28+j*3,11+j,P.lime) }
        case .song:
            r.box(6,8,32,19,P.canvas,earth)
            for x in [6,35] {
                r.box(x-2,6,6,24,brass,earth)
                r.rect(x-1,7,2,22,shine)
                r.rect(x-2,9,6,2,clay)
                r.rect(x-2,25,6,2,clay)
            }
            for i in 0...4 { r.rect(9,12+i*2,24,1,brass) }
            for x in [12,19,29] {
                let y = x == 19 ? 16 : 14
                r.blob(x,y,2,1,ink)
                r.rect(x+1,y,1,7,ink)
                r.rect(x+1,y+6,3,1,ink)
            }
            r.rect(23,12,3,8,P.canvas)
        case .chart:
            r.blob(22,17,16,12,ink)
            r.blob(22,18,15,12,metal)
            r.blob(23,17,13,11,P.dark)
            r.line(10,23,15,27,steel)
            r.line(15,27,23,28,glint)
            let stars = [(12,17),(16,21),(21,20),(25,24),(31,17),(27,11),(21,13)]
            for i in 1..<stars.count {
                let (a,b) = stars[i-1], (x,y) = stars[i]
                r.line(a,b,x,y,0x728cb1)
            }
            for (i,p) in stars.enumerated() {
                r.rect(p.0-1,p.1,3,1,i == 3 ? shine : P.aqua)
                r.rect(p.0,p.1-1,1,3,P.ice)
                r.dot(p.0,p.1,P.snow)
            }
        case .sign:
            r.line(10,22,22,30,brass)
            r.line(22,30,34,22,shine)
            r.box(5,7,34,17,earth,ink)
            r.box(7,9,30,13,P.canvas,brass)
            for i in 0...2 {
                r.rect(13+i*6,12,4,7,clay)
                r.rect(14+i*6,14+i%2,1,4,P.canvas)
            }
            r.rect(12,11,18,1,ink)
            r.rect(32,19,2,2,P.lime)
            r.rect(9,13,2,2,P.lime)
        }
        return r
    }
}
extension Raster {
    /// A quiet little gallery. The brass dial marks the object's discovery,
    /// with the actual illustration lifted clear of the flagstones.
    public static func vitrine(_ item: Keepsake, recovered: Bool) -> Raster {
        var r = Raster(width:180,height:88,background:0x112733)
        let teal: Ink = 0x2c555d, low: Ink = 0x1c3b48
        let brass: Ink = recovered ? 0xffc673 : 0x67a29c
        let shade: Ink = recovered ? 0x9e654a : 0x40626b
        r.blob(90,46,61,50,0x183442)
        r.blob(90,46,46,41,0x1c414f)
        for i in 0..<50 {
            let x = 12+(i*71+item.rawValue*3)%155, y = 18+(i*i*29+i*3)%63
            if abs(x-90) < 38 { continue }
            r.dot(x,y,i%4 == 0 ? brass : 0x468387)
        }
        for i in 0..<2 {
            let sign = i == 0 ? 1 : -1
            func px(_ offset:Int, _ width:Int = 1) -> Int { i == 0 ? offset : 180-offset-width }
            for layer in 0..<3 {
                let color: Ink = [0x1c3b48,0x0e212d,0x244c58][layer]
                for y in 0...48 {
                    let dx = 15 + layer*3 + Int(70*(1 - sqrt(max(0,1.0-Double(y*y)/2704.0))))
                    r.rect(px(0,dx),40+y,dx,1,color)
                }
            }
            r.rect(px(0,23),0,23,43,teal)
            r.rect(px(13,4),4,4,54,low)
            r.rect(px(19,3),0,3,53,0x447478)
            r.rect(px(5,2),0,2,61,0x39707a)
            r.rect(px(0,27),43,27,5,low)
            r.rect(px(0,26),47,26,1,brass)
            r.rect(px(0,26),44,26,2,shade)
            r.rect(px(0,25),17,25,3,shade)
            r.rect(px(0,25),18,25,1,brass)
            let hook = px(34)
            r.rect(hook,56,1,14,shade)
            r.box(hook-3,47,7,10,shade,0x152533)
            r.rect(hook-1,49,3,7,brass)
            r.dot(hook,51,0xfff5cf)
            r.rect(hook-2,57,5,1,brass)
            r.dot(hook,46,brass)
            for j in 0...7 {
                let x = px(2+j*5), y = 17+j*11%18
                r.line(x,9,x-sign*2,y,low)
                r.blob(x-sign*2,y-1,2,3,0x2b715f)
                r.line(x-sign*2,y,x+sign,y+3,0x7aae7b)
                if j%3 == 1 { r.rect(x-2,y+3,2,2,brass) }
            }
            let x = px(40), y = i == 0 ? 39 : 64
            r.rect(x,y-2,1,5,brass)
            r.rect(x-1,y,3,1,brass)
            r.dot(x,y,0xfffdea)
        }
        r.rect(0,0,180,12,0x132831)
        r.rect(0,11,180,2,0x446564)
        for i in 0..<13 { r.rect(i*16-5,4,15,4,0x203944) }
        r.rect(30,0,120,6,0x385661)
        r.rect(35,6,110,3,0x48656b)
        r.rect(39,9,102,5,0x293b4c)
        r.rect(36,13,108,3,shade)
        r.rect(37,16,106,1,brass)
        r.blob(90,17,29,2,0x142733)
        r.box(83,5,14,8,brass,0x283342)
        r.rect(84,7,12,5,shade)
        for i in 0..<(item.rawValue%6+1) { r.rect(84+i*2,8,1,3,brass) }
        r.stamp(.keepsake(item),x:46,y:12,scale:2)
        return r
    }
}
