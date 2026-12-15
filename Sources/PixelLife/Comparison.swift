import SwiftUI
import PixelArt
import WorldCore

/// The reader owns only the cut position. Dragging cannot send game events,
/// move the desktop camera or re-evaluate the entire scrollable journal.
@MainActor
final class TimeDivider: ObservableObject {
    @Published var fraction = 0.5

    func move(to x: Double) {
        guard x.isFinite else { return }
        fraction = max(0.04,min(0.96,x))
    }
}

struct CutControl: View {
    @ObservedObject var divider: TimeDivider

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let u = (size.width*divider.fraction).rounded()
            ZStack {
                Color.clear
                Rectangle().fill(Color.gold.opacity(0.92)).frame(width:1.5,height:size.height)
                    .position(x:u,y:size.height/2)
                Image(systemName:"arrow.left.and.right").font(.system(size:12,weight:.bold))
                    .foregroundStyle(Color.stage).frame(width:28,height:28)
                    .background(Color.gold,in:Circle()).shadow(color:.black.opacity(0.24),radius:2,y:1)
                    .position(x:u,y:min(size.height*0.22,28))
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0).onChanged { gesture in
                if size.width > 0 { divider.move(to:gesture.location.x/size.width) }
            })
            .help("左右拖动看同一地点的过去和今天")
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("今昔分隔线")
            .accessibilityValue("旧景占百分之\(Int((divider.fraction*100).rounded()))")
            .accessibilityAdjustableAction { action in
                divider.move(to:divider.fraction + (action == .increment ? 0.1 : -0.1))
            }
        }
    }
}

extension Host {
    /// Light is a common reference here. Weather, buildings, outfits, motion
    /// and the inhabitants on the right belong to the living world.
    func presentDayScene(_ live: SceneInput, matching photo: SceneInput) -> SceneInput {
        var current = live
        current.closeUp = true
        current.light = photo.light
        current.showSun = photo.showSun
        current.showMoon = photo.showMoon
        current.highlight = nil
        current.charge = 0
        current.stroke = []
        current.hover = nil
        current.wake = nil
        return current
    }
}

