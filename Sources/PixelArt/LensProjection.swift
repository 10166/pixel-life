import Foundation
import WorldCore

/// The layer starts on a whole point. The first and last sprite columns
/// may be partially visible, so round *outwards* when cutting the raster.
/// Hit testing still uses fractions of the entire, uncut strip.
public struct LensProjection: Equatable, Sendable {
    public let columns: Range<Int>
    public let layerX: Double
    public let offset: Double
    public let visible: Double
    public let scale: Double
    public let width: Int

    public init(width: Int, points: Double, center: Double, zoom: Double) {
        self.width = max(1,width)
        let w = Double(self.width)
        scale = max(1,zoom)
        visible = min(1,points/(w*scale))
        let start = min(1-visible,max(0,center-visible/2))
        let shift = (start*w*scale).rounded()
        offset = shift/(w*scale)
        // The low edge may need one partially hidden column. Retain it at
        // both ends to keep the IOSurface pool the same size while panning.
        let count = max(1,min(self.width,Int(ceil(points/scale))+1))
        let first = min(self.width-count,max(0,Int(shift/scale)))
        columns = first..<(first+count)
        layerX = Double(first)*scale-shift
    }
}

extension SceneInput {
    /// The native renderer may skip creating off-camera sprites. The margins
    /// include shadows, local animations, and the largest secondary building.
    @inline(__always) func intersects(_ center: Int, margin: Int) -> Bool {
        guard let columns else { return true }
        return center+margin >= columns.lowerBound && center-margin < columns.upperBound
    }
}

extension Strip {
    public mutating func paintLens(_ world: World, in view: Viewport,
                                   input: SceneInput, camera: LensProjection) -> Raster {
        precondition(camera.width == view.width)
        var local = input
        local.columns = camera.columns
        return paint(world,in:view,input:local).slice(camera.columns)
    }
}
