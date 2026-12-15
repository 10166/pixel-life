import Foundation
import WorldCore

public enum Pose: Sendable, CaseIterable {
    case idle, walking, working, fleeing, looking, dancing
}

extension Raster {
    private static let clothes: [[Ink]] = [
        [P.coral,0xcb5f36,0xb94c38,0xe69043],
        [0x34737a,0x58783e,0x218986,0x697fbd],
        [0xb43434,0xb65135,0x875088,0xb8364d],
        [0x3e6588,0x638890,0x314968,0x587494],
        [0x2e8fba,0x338684,0xe78248,0x7153aa,0x3871b2,0xd65564],
        [0xe1eaf0,0xbde9f1,0xc9c5ed,0xe4eef6]
    ]
    /// A shared articulated skeleton with separate headwear, silhouette and tool poses.
    public static func person(era: Era, pose: Pose, phase: Int, job: Job,
                              variant: Int, child: Bool = false, close: Bool = false, night: Bool = false,
                              stage: LifeStage = .adult) -> Raster {
        var r = Raster(width: 21, height: 21)
        let k = phase % 8
        let moving = pose == .walking || pose == .fleeing
        let hands = [0,1,3,4,4,3,2,1][k]
        let lift = pose == .working ? hands : (pose == .looking ? 4 : 0)
        let stride = moving ? [0,1,2,1,0,-1,-2,-1][k] : 0
        let dance = pose == .dancing ? [1,2,1,0,0,1,0,0][k] : 0
        let hop = (moving && k%4 == 2 ? 1 : 0) + dance
        let base = (child ? 2 : 4) + hop
        let lean = pose == .fleeing ? 1 : (pose == .working && hands == 0 ? 1 : 0)
        let x = 10+lean
        let cloth = Self.clothes[era.rawValue]
        let shirt = cloth[(variant + variant/7) % cloth.count]
        let scarf: Ink = [P.gold,P.coral,P.honey,P.ice,P.pink,P.aqua][variant%6]
        let skin: Ink = [0xffbf7c, 0xffd592, 0xc78254, 0xefab67][variant%4]
        let hair: Ink = stage == .elder ? 0xc6c7be : (variant%5 == 2 ? P.bark : P.edge)
        let footL = x-2-stride, footR = x+1+stride
        r.line(x-1, base, footL, hop, P.dark)
        r.line(x+1, base, footR, hop, P.edge)
        r.rect(footL, hop, 2, 1, P.edge)
        r.rect(footR, hop, 2, 1, P.bark)
        r.box(x-3, base-1, 6, 6, shirt, P.edge)
        r.rect(x-2, base, 3, 4, shirt)
        r.rect(x-2, base, 1, 4, shirt.mixed(P.edge,80))
        let brow = base+7
        r.box(x-3, base+4, 7, 6, skin, hair)
        r.rect(x-2, brow+1, 5, 1, hair)
        r.rect(x-3, brow-2, 2, 4, hair)
        r.dot(x+2, brow + (pose == .looking ? 1 : 0), P.edge)
        r.dot(x+3, brow-1, skin)
        r.dot(x+1,brow, P.edge)
        if night { r.rect(x,brow-1,2,1,0xe6ad6c) }
        r.rect(x-2, base+3, 5, 1, scarf)
        if close {
            r.dot(x,brow,P.snow)
            r.dot(x,brow-1,0xe77c51)
            r.dot(x+1,base+2,P.gold)
            r.dot(x+1,base+1,P.honey)
            r.rect(x-3,base+6,1,2,skin)
        }
        switch era {
        case .camp:
            r.rect(x-3,brow+2,6,1,hair)
            r.rect(x-4,brow,2,2,hair)
            r.rect(x-4,base+2,4,2,scarf)
            r.rect(x-5,base+1,2,2,P.coral)
            if job == .sheep || pose == .working {
                let ax = x+5+stride/2
                r.line(ax, hop, ax+lift/2, 13+hop, P.wood)
                r.rect(ax+lift/2-1, 13+hop, 3, 1, P.canvas)
            }
        case .village:
            r.rect(x-5,brow+1,11,1,P.bark)
            r.rect(x-4,brow+2,9,1,P.gold)
            r.rect(x-2,brow+3,5,1,P.honey)
            if pose == .working {
                r.line(x+2,base+1,x+6,1+lift,P.wood)
                r.rect(x+5,1+lift,3,2,P.leaf)
                r.dot(x+6,3+lift,P.lime)
            }
        case .kingdom:
            r.rect(x-3,brow+1,7,2,P.dark)
            r.rect(x-1,brow+3,3,2,hair)
            r.rect(x-3,brow+1,7,1,P.brick)
            r.rect(x-4,base-1,7,2,P.brick)
            r.line(x-3,base+4,x+1,base,P.gold)
            if pose == .working || job == .carry {
                r.box(x+2,base+lift,5,4,P.canvas,P.bark)
                r.dot(x+4,base+lift+1,P.red)
            }
        case .steam:
            r.rect(x-3,brow+1,8,2,P.slate)
            r.rect(x-2,brow+3,5,1,P.iron)
            r.rect(x+2,brow+2,2,2,P.lamp)
            r.rect(x-2,base+1,1,3,P.iron)
            r.rect(x,base+1,1,3,P.iron)
            if pose == .working {
                r.line(x-1,base+3,x+6,lift+1,P.cedar)
                r.blob(x+6,lift+1,2,1,P.dark)
                r.dot(x+6,lift+2,P.iron)
            }
        case .electric:
            r.rect(x-3,brow+2,5,1,hair)
            if variant%4 == 2 {
                r.rect(x-5,brow-2,2,4,hair)
                r.dot(x-4,brow+1,scarf)
            } else if variant%4 == 3 {
                r.rect(x-3,brow+2,8,1,P.dark)
                r.rect(x-2,brow+3,5,1,scarf)
            } else if variant%4 == 1 {
                r.rect(x+1,brow,3,1,0x294062)
                r.dot(x+2,brow,P.pale)
            }
            r.box(x-5,base-1,4,6,scarf,P.edge)
            r.rect(x-4,base+2,2,1,P.coral)
            r.rect(x+1,base,1,4,P.snow)
            if pose == .working {
                r.box(x+2,base+lift,5,4,P.canvas,P.cedar)
                r.rect(x+4,base+lift,1,4,P.honey)
            }
        case .orbital:
            r.blob(x,brow,4,3,P.slate)
            r.blob(x,brow+1,3,3,P.ice)
            r.rect(x-1,brow-1,5,3,P.plum)
            r.rect(x,brow+1,3,1,P.signal)
            r.rect(x-4,brow-1,2,3,P.violet)
            r.rect(x-4,base,2,4,P.iron)
            r.rect(x,base+1,2,1,P.neon)
            if pose == .working || job == .carry {
                r.box(x+2,base+lift,5,4,P.signal,P.plum)
                r.dot(x+5,base+1+lift,P.ice)
            }
        }
        let hand = x+3-stride/2
        let reach = base+1+lift+dance
        r.line(x-1,base+2,hand-1,reach,shirt)
        r.rect(hand-1,reach,2,2,skin)
        if pose == .looking {
            r.dot(x+3,brow+1,skin)
            if child && job == .observe {
                r.line(x+2,base+3,x+5,base+6,shirt)
                r.line(x+5,base+6,x+7,base+8,skin)
                r.dot(x+7,base+9,skin)
            }
        }
        if job == .food || (job == .carry && era < .kingdom) {
            r.box(x-5,base,4,4,P.cedar,P.bark)
            r.rect(x-5,base+3,4,1,P.gold)
            r.dot(x-4,base+4,P.coral)
        }
        if stage == .elder && !child {
            r.rect(x-3,brow-2,2,4,0xe1d8bd)
            r.dot(x-1,brow+1,P.snow)
            if variant.isMultiple(of:2) && era != .orbital {
                r.rect(x+1,brow-3,2,2,0xf7e3bf)
            }
        } else if stage == .apprentice && !child {
            r.rect(x-3,base+3,5,1,P.coral)
            r.rect(x-5,base+2,3,1,P.honey)
        }
        if night && (job == .watch || (variant % 5 == 1 && era < .electric)) {
            r.rect(hand+1,base,1,4,P.bark)
            r.box(hand,base-2,4,4,P.lamp,P.bark)
        }
        return r
    }

    public static func sheep(phase: Int, grazing: Bool = false, bell: Bool = false) -> Raster {
        var r = Raster(width: 19, height: 12)
        let shift = grazing ? 0 : [0,1,0,-1][phase%4]
        for i in [-1,1] {
            r.rect(7+i*4+shift, 0, 2, 4, P.edge)
            r.rect(7+i*4-shift, 1, 2, 3, P.bark)
        }
        r.blob(7, 5, 7, 3, P.dark)
        r.blob(7, 6, 6, 3, 0xe8d7ae)
        for u in [3,7,10] { r.blob(u, 7+(u%2), 2, 2, P.snow) }
        r.rect(2,6,10,2,P.snow)
        let h = grazing ? 4 + (phase/3)%2 : 7
        r.blob(14,h,3,2,P.bark)
        r.rect(12,h+1,2,3,P.dark)
        r.dot(16,h,P.snow)
        r.rect(12,h+2,4,1,P.canvas)
        if bell {
            r.rect(12,h-2,2,3,P.coral)
            r.rect(12,h-3,3,2,P.gold)
            r.dot(13,h-2,P.lamp)
        }
        return r
    }

    static func fox(_ phase: Int) -> Raster {
        var r = Raster(width:25, height:13)
        let up = (phase%4)/2
        let fur = P.coral
        r.blob(12, 5+up, 6, 2, P.bark)
        r.rect(8, 5+up, 10, 3, fur)
        for i in [8,15] {
            r.line(i,5,i+(phase%3)-1,0,P.bark)
            r.line(i+1,5,i-(phase%3)+1,1,P.bark)
        }
        r.line(6,4,2,8+up,fur)
        r.line(7,4,3,8+up,fur)
        r.rect(1,8+up,3,2,P.snow)
        r.rect(15,6+up,6,4,fur)
        r.rect(16,10+up,1,2,P.bark)
        r.dot(19,10+up,P.bark)
        r.rect(18,6+up,4,2,P.canvas)
        r.dot(20,8+up,P.edge)
        r.dot(22,7+up,P.edge)
        return r
    }
}
