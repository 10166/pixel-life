import SwiftUI
import PixelArt
import WorldCore

extension Host {
    func visitMarket(_ site: Int) {
        guard section == .watch, site == world.marketSite, pendingImpact == nil else { return }
        disarm()
        frameTile(site)
        // An invitation positions the lens. Rain still requires a deliberate click.
        if world.economy.market == nil { toggleLensSpell(.rain) }
    }
}

struct LivelihoodMenu: View {
    @ObservedObject var host: Host
    let site: Int
    private var world: World { host.world }
    private var market: Market? { world.economy.market }

    var body: some View {
        Menu {
            if let origin = world.journal.last(where:{ $0.kind == .route && $0.epoch == world.epoch }) {
                Button("为什么选择" + world.route.rawValue + "？") { host.reveal(origin) }
                Divider()
            }
            if let market {
                Button(market.stall + "　·　" + world.marketHint) { host.visitMarket(site) }
                if let first = world.journal.first(where:{ $0.id == market.rain }) {
                    Button("回看促成互市的那场雨") { host.reveal(first) }
                }
            } else {
                Button("去" + world.tiles[site].name + (site == 9 ? "聚雨试种蓝麦…" : "聚雨试养一群羊…")) {
                    host.visitMarket(site)
                }
            }
        } label: {
            HStack(spacing:4) {
                if market != nil { Image(systemName:"arrow.left.arrow.right").font(.system(size:10,weight:.bold)) }
                Text(market?.open == true ? "农牧互市" : world.route.rawValue)
                    .font(.system(size:13,weight:.semibold)).lineLimit(1)
            }.foregroundStyle(Color.script)
        }.menuStyle(.borderlessButton).fixedSize()
            .help(world.route.rawValue + "　·　" + world.marketHint)
    }
}

struct MarketReport: View {
    @ObservedObject var host: Host
    let market: Market
    var body: some View {
        let scene = host.world
        let entry = scene.journal.first { $0.id == (market.opening ?? market.rain) }
        let stage = market.open ? "已交换 \(market.trades) 次" : "备料 \(market.work) / 2"
        let shop = Raster.market(scene.era,wheat:market.growsWheat,work:market.work,
                                 trading:market.trading(on:scene.day),phase:2)
        HStack(alignment:.center,spacing:12) {
            PixelStamp(image:shop.illuminated().image(),scale:1.75)
                .frame(width:73,height:55).background(Color.stage,in:RoundedRectangle(cornerRadius:7))
            VStack(alignment:.leading,spacing:7) {
                HStack {
                    if let entry {
                        Button { host.reveal(entry) } label: {
                            Label(market.stall,systemImage:"clock.arrow.circlepath")
                        }.buttonStyle(.plain).foregroundStyle(Color.script)
                    } else { Text(market.stall).foregroundStyle(Color.script) }
                    Spacer()
                    Text(stage).footnoteStyle()
                }.font(.system(size:13,weight:.semibold))
                Text(scene.marketHint).font(.system(size:13)).foregroundStyle(Color.pen)
                    .lineLimit(2).lineSpacing(3)
            }
        }
    }
}

