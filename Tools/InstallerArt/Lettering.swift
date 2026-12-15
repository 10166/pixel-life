import Foundation
import PixelArt

// Four hand-set 16-dot characters and a compact 5 x 7 English line.
// The Finder labels themselves are left to macOS and follow the system locale.
extension Raster {
    static var lettering: Raster {
        var ink = Raster(width:76,height:16)
        func stroke(_ x: Int,_ y: Int,_ u: Int,_ v: Int) {
            for i in 0...1 {
                for j in 0...1 {
                    ink.line(x+i,14-y+j,u+i,14-v+j,0xfff4c8)
                }
            }
        }
        stroke(0,7,14,7)
        stroke(20,4,34,4)
        stroke(30,0,30,13)
        stroke(27,14,29,14)
        stroke(23,7,25,9)
        stroke(46,0,47,1)
        stroke(40,3,54,3)
        stroke(43,5,45,8)
        stroke(45,8,49,12)
        stroke(49,12,53,14)
        stroke(51,5,49,8)
        stroke(49,8,45,12)
        stroke(45,12,41,14)
        stroke(60,2,60,12)
        stroke(64,2,64,11)
        for y in [2,6,11] { stroke(60,y,64,y) }
        stroke(67,1,67,11)
        stroke(67,11,65,14)
        stroke(74,1,74,13)
        for y in [1,5,9] { stroke(67,y,74,y) }
        stroke(72,14,74,14)
        for y in 0..<16 {
            for x in 0..<76 where ink.read(x,y) != 0 {
                ink.dot(x,y,y<2 ? 0xf6be73 : y<7 ? 0xffdf96 : 0xfff2bd)
            }
        }
        return ink
    }

    mutating func caption() {
        let glyphs: [Character:[Int]] = [
            "P":[30,17,17,30,16,16,16], "I":[31,4,4,4,4,4,31],
            "X":[17,17,10,4,10,17,17], "E":[31,16,16,30,16,16,31],
            "L":[16,16,16,16,16,16,31], "F":[31,16,16,30,16,16,16]
        ]
        var x = width/2-39
        for letter in "PIXEL LIFE" {
            if let glyph = glyphs[letter] {
                for (y,row) in glyph.enumerated() {
                    for i in 0..<5 where row & (16 >> i) > 0 {
                        dot(x+i,187+(6-y),0x9bded3)
                    }
                }
                x += 8
            } else { x += 10 }
        }
    }

    mutating func path(_ frame: Int) {
        let pearl: Ink = 0xffedb1
        let gold: Ink = 0xffbd59
        for x in stride(from:135,to:242,by:6) {
            if abs(x-width/2)<15 { continue }
            let y = 139 + Int(6.0*sin(.pi*Double(x-135)/108.0))
            rect(x,y-1,3,2,0x245270)
            rect(x,y,3,2,x < 189 ? 0xffefb0 : gold)
        }
        for s in [-1,1] {
            for i in 0...7 { rect(244-i,137+s*i,3,3,0x264960) }
        }
        for s in [-1,1] {
            for i in 0...7 { rect(244-i,139+s*i,3,2,i<3 ? pearl : gold) }
        }
        let y = 141 + Int(2*sin(Double(frame)*0.26))
        stamp(Raster.sheep(phase:frame+1,bell:true).illuminated(),x:181,y:y)
        rect(193,y+4,3,1,gold)
        spark(201,y+10,size:1,color:pearl)
        spark(176,y+4,size:1,color:gold)
    }
}
