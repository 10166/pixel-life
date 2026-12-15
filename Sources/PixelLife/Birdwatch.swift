import SwiftUI
import PixelArt
import WorldCore

extension Host {
    func bird(at index: Int) -> BirdFlight? {
        let width = layout.viewport.width
        guard let f = BirdFlight.position(index,world:world,scene:input,width:width),
              (0..<width).contains(f.x) else { return nil }
        return f
    }

    func followBird(_ index: Int) {
        guard let flight = bird(at:index) else { return }
        disarm()
        followTrain = false
        subject = .bird(index)
        camera = Double(flight.x)/Double(layout.viewport.width)
        selection = World.tile(at:camera)
    }
}

struct Birdwatch: View {
    @ObservedObject var host: Host
    let flight: BirdFlight

    private var image: CGImage {
        var card = Raster(width:31,height:23,background:0x97d6d3)
        card.bird(BirdFlight(kind:flight.kind,x:15,y:11,stroke:0,east:true),close:true)
        return card.image()
    }

    private var tile: Tile { host.world.tiles[host.selection] }
    private var note: String {
        if host.reduced { return "已跟随系统设置，飞鸟在这个位置停留。" }
        if host.activeWeather.isWet || tile.rain > 0 { return "雨把空中的小虫带到低处，鸟群也飞低了。" }
        if host.world.prediction?.weather.isWet == true && host.weatherOverride == nil {
            return "气流正在变化，鸟群飞得比平时低。卫星也捎来了雨信。"
        }
        let hour = host.sky.local(at:tile.position)
        if host.world.era >= .electric && (10...19).contains(tile.id) && flight.y >= 32 &&
           (hour < 5.5 || hour > 18) {
            return "它们抬高了翅膀，越过亮着灯的街区。"
        }
        if tile.ground.water { return "水面上倒映着翅膀的影子。" }
        return flight.kind.mark
    }

    var body: some View {
        VStack(alignment:.leading,spacing:10) {
            HStack(spacing:12) {
                PixelStamp(image:image,scale:2).clipShape(RoundedRectangle(cornerRadius:7))
                VStack(alignment:.leading,spacing:4) {
                    Text(flight.kind.rawValue).font(.system(size:17,weight:.bold))
                    Text((flight.east ? "向东" : "向西") + (flight.gliding ? "滑翔" : "振翅") +
                         "　·　" + (host.selectedBird == 0 ? "领飞" : "伴飞"))
                        .footnoteStyle()
                }
                Spacer()
                Button { host.subject = nil } label: { Image(systemName:"xmark") }
                    .buttonStyle(.plain).accessibilityLabel("停止跟随飞鸟")
            }
            Text(note).font(.system(size:14)).lineLimit(2).lineSpacing(4)
            Spacer(minLength:0)
            HStack {
                Label("飞过" + tile.name,systemImage:"scope").footnoteStyle()
                Spacer()
                Button { host.frameTile(tile.id) } label: {
                    Label("停在这里",systemImage:"mappin")
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:11,y:6))
            }
        }
    }
}

