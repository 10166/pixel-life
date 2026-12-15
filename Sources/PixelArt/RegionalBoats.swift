import WorldCore

extension Raster {
    /// A shared waterline and boarding point also keep the ferryman and the
    /// cargo aligned in narrated scenes. Only open-water craft carry tall rigs.
    public static func boat(_ era: Era, phase: Int, homeland: Homeland) -> Raster {
        var r = Raster(width:27,height:20)
        let k = phase % 8
        let swell = [0,0,1,1,1,1,0,0][k]
        if era >= .electric {
            r.commuter(era,homeland,k)
        } else {
            let steam = era == .steam
            let hulk: Ink = steam ? P.slate : P.wood
            r.rect(3,0,20,1,P.edge)
            r.rect(2,1,22,2,hulk)
            r.rect(1,2,24,2,hulk)
            r.trim(0,3,27,steam ? P.pale : P.canvas)
            r.rect(23,2,2,1,P.lamp)
            if steam {
                r.steamer(homeland,k)
            } else {
                switch homeland {
                case .jiangnan:
                    // Bamboo ribs under an oiled cloth roof. A lantern swings at the bow.
                    for i in -7...7 {
                        let h = 7-i*i/8
                        let x = 11+i
                        r.rect(x,5,1,h,P.dark)
                        r.rect(x,5,1,h-1,i%4 == 0 ? P.iron : 0x345364)
                        r.dot(x,4+h,P.pale)
                    }
                    r.rect(13,5,3,5,P.bark)
                    r.line(21,4,26,7,P.cedar)
                    r.line(8,6,1+swell*2,0,P.canvas)
                    if era == .kingdom {
                        r.rect(20,5,1,10,P.bark)
                        r.rect(19,14,7,1,P.wood)
                        r.line(23,14,23+swell,12,P.canvas)
                        r.rect(22+swell,9,3,4,P.coral)
                        r.rect(23+swell,10,1,2,P.lamp)
                    } else {
                        r.rect(2,4,1,4,P.cedar)
                        r.dot(2,8,P.lamp)
                    }
                case .setouchi:
                    r.line(0,6,6,3,P.cedar)
                    r.line(21,4,26,8,P.cedar)
                    let top = era == .village ? 13 : 18
                    r.rect(10,4,1,top-3,P.bark)
                    r.line(21,5,10,top,P.canvas)
                    for j in 0..<(top-6) {
                        let bow = (j+1)*(top-j-5)/23
                        let len = (era == .village ? 5 : 8) + (swell == 1 && j>1 ? 1 : 0)
                        r.rect(10-len-bow,6+j,len,1,j<2 ? P.blue : P.snow)
                        r.dot(9-bow,6+j,P.canvas)
                    }
                    r.rect(11,top-1,4,2,P.coral)
                    r.rect(15,top-1+swell,2,1,P.flame)
                    for i in 0...2 { r.dot(14+3*i,2,P.honey) }
                case .pacific:
                    // A cedar skiff. Its two oars sweep back on the recovery stroke.
                    for x in [6,15] {
                        let o = [0,2,4,6,6,4,2,0][k]
                        r.line(x,6,x+o,1,P.canvas)
                        r.rect(x+o,0,3,2,P.cedar)
                        r.rect(x+o+1,0,2,1,P.honey)
                    }
                    r.line(0,7,5,3,P.wood)
                    r.line(21,3,26,6,P.wood)
                    r.rect(3,3,21,1,P.coral)
                    if era == .kingdom {
                        r.rect(12,5,1,15,P.bark)
                        for j in 0..<13 {
                            let extent = 9-2*j/3
                            r.rect(13,6+j,extent,1,j%6<3 ? P.coral : P.canvas)
                            r.rect(12-extent,6+j,extent-1,1,P.snow)
                        }
                    } else {
                        r.rect(20,5,3,4,P.canvas)
                        r.rect(19,8,5,1,P.brick)
                    }
                }
            }
        }
        r.rect(k%4,swell,2,1,P.ice)
        return r
    }

    private mutating func steamer(_ home: Homeland, _ k: Int) {
        let tower = home == .jiangnan ? 16 : 7
        box(5,4,16,6,P.window,P.edge)
        for x in [6,10,14,18] { rect(x,5,1,4,P.canvas) }
        trim(3,9,20,home == .jiangnan ? P.sea : P.snow)
        rect(tower,11,3,5,P.dark)
        rect(tower,13,3,2,P.coral)
        rect(tower-k/3,16,2,1,P.pale)
        rect(tower-3-k/3,17+(k/4),3,1,P.iron)
        switch home {
        case .jiangnan:
            line(3,9,0,12,P.pine)
            line(22,9,25,12,P.pine)
            for x in [3,22] { rect(x,6,2,3,P.red); dot(x,7,P.lamp) }
        case .setouchi:
            box(12,11,8,4,P.window,P.canvas)
            trim(11,14,10,P.blue)
            rect(1,3,24,1,P.aqua)
        case .pacific:
            blob(13,5,5,5,P.bark)
            blob(13,5,4,4,P.coral)
            for i in stride(from:0,to:8,by:2) {
                let d = (k+i)%8
                line(13,5,13+[4,3,0,-3,-4,-3,0,3][d],5+[0,3,4,3,0,-3,-4,-3][d],P.canvas)
            }
            rect(12,4,3,3,P.wood)
            rect(17,11,2,4,P.edge)
        }
    }

    /// The river shuttles must fit below both the viaduct and the maglev deck.
    private mutating func commuter(_ era: Era, _ home: Homeland, _ k: Int) {
        let hover = era == .orbital
        if hover {
            for x in [4,16] {
                rect(x,1,7,1,Port.alloy)
                rect(x+(k/2)%3,0,4,1,P.signal)
                rect(x+1,2,4,1,Port.tide)
            }
        } else {
            rect(3,0,20,3,P.sea)
            rect(2,1,22,1,P.blue)
        }
        rect(1,3,24,2,Port.shell)
        rect(3,4,19,3,Port.dusk)
        rect(4,5,17,1,hover ? P.signal : P.glass)
        dot(24,3,P.lamp)
        switch home {
        case .jiangnan:
            trim(5,6,15,Port.white)
            for x in [4,19] {
                rect(x,5,2,3,P.coral)
                dot(x+1,8,P.lamp)
            }
            for x in [9,12,15] { dot(x,5,Port.shell) }
        case .setouchi:
            for x in [5,11,17] {
                rect(x,5,1,2,Port.shell)
                rect(x-1,7,1,1,Port.sea)
                rect(x,7,4,2,Port.white)
            }
            rect(2,3,17,1,Port.tide)
        case .pacific:
            rect(2,7,13,1,Port.ember)
            rect(4,8,7,1,Port.white)
            line(14,7,20,4,Port.white)
            rect(17,3,10,1,Port.orange)
            dot(25,4,Port.white)
        }
    }
}
