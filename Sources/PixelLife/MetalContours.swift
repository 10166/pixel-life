import Metal
import IOSurface
import QuartzCore
import PixelArt

/// Optional high-contrast pass only. The main game doesn't load a Metal
/// pipeline at launch, and users without unified memory keep the SIMD path.
@MainActor
final class MetalContours {
    @MainActor
    final class Kernel {
        static let shared = Kernel()
        let device: (any MTLDevice)?
        private(set) var pipeline: (any MTLComputePipelineState)?
        private(set) var loading = false
        private(set) var failure: String?

        private init() {
            guard let device = MTLCreateSystemDefaultDevice(), device.hasUnifiedMemory,
                  device.supportsFamily(.apple4) else {
                self.device = nil
                return
            }
            self.device = device
            loading = true
            Task {
                defer { loading = false }
                do {
                    let library = try await device.makeLibrary(source:Self.source,options:nil)
                    guard let kernel = library.makeFunction(name:"pixelRim") else {
                        failure = "missing pixelRim"
                        return
                    }
                    pipeline = try await device.makeComputePipelineState(function:kernel)
                } catch {
                    failure = error.localizedDescription
                }
            }
        }

        // Integers keep both scaling and RGB blending bit-identical to EdgeMap.
        // The stencil sees only the coverage mask. No filtering or extra pixels
        // are introduced into the transparent sky or single-pixel antennas.
        private static let source = #"""
        #include <metal_stdlib>
        using namespace metal;
        inline uint readAt(device const uint *src, uint2 p, uint4 d) {
            uint2 q = ((p*2+1)*d.xy)/(d.zw*2);
            return src[q.y*d.x+q.x];
        }
        inline uint3 rgb(uint c) {
            return uint3(c>>16, c>>8, c)&255;
        }
        kernel void pixelRim(device const uint *src [[buffer(0)]],
                             constant uint4 &size [[buffer(1)]],
                             texture2d<float,access::write> dst [[texture(0)]],
                             uint2 p [[thread_position_in_grid]]) {
            if (any(p >= size.zw)) return;
            uint c = readAt(src,p,size);
            uint3 value = rgb(c);
            if (c && all(p > 0) && all(p+1 < size.zw)) {
                bool top = !readAt(src,p-uint2(0,1),size);
                bool bottom = !readAt(src,p+uint2(0,1),size);
                bool left = !readAt(src,p-uint2(1,0),size);
                bool right = !readAt(src,p+uint2(1,0),size);
                if ((top || bottom || left || right) && !(top && bottom) && !(left && right)) {
                    uint luma = value.r*3 + value.g*6 + value.b;
                    uint ink, t;
                    if (top || left) {
                        ink = luma < 1350 ? 0xc5e3f5 : 0xffecd1;
                        t = luma < 1350 ? 145 : 75;
                    } else {
                        ink = luma > 850 ? 0x17223e : 0x101531;
                        t = luma > 850 ? 175 : 120;
                    }
                    value = (value*(256-t) + rgb(ink)*t)>>8;
                }
            }
            dst.write(float4(float3(value),c>>24)/255.0f,p);
        }
        """#
    }

    private struct Slot {
        let surface: IOSurfaceRef
        let texture: any MTLTexture
    }
    private let device: any MTLDevice
    private let queue: any MTLCommandQueue
    private let pipeline: any MTLComputePipelineState
    private var source: (any MTLBuffer)?
    private var slots = [Slot]()
    private var pending: IOSurfaceRef?
    private weak var destination: CALayer?
    private(set) var displayed: IOSurfaceRef?
    private(set) var failed = false
    var busy: Bool { pending != nil }

    init?() {
        let kernel = Kernel.shared
        guard let device = kernel.device, let pipeline = kernel.pipeline,
              let queue = device.makeCommandQueue(maxCommandBufferCount:2) else { return nil }
        self.device = device
        self.pipeline = pipeline
        self.queue = queue
    }

    private func acquire(_ w: Int, _ h: Int) -> Slot? {
        if let first = slots.first, first.texture.width != w || first.texture.height != h {
            slots.removeAll()
        }
        if let slot = slots.first(where:{ $0.surface !== displayed && !IOSurfaceIsInUse($0.surface) }) {
            return slot
        }
        guard slots.count < 3, let surface = FrameSurfaces.allocate(width:w,height:h) else { return nil }
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat:.bgra8Unorm,width:w,height:h,mipmapped:false)
        descriptor.storageMode = .shared
        descriptor.usage = [.shaderWrite]
        guard let texture = device.makeTexture(descriptor:descriptor,iosurface:surface,plane:0) else { return nil }
        let slot = Slot(surface:surface,texture:texture)
        slots.append(slot)
        return slot
    }

    /// Only one upload is in flight. An overloaded GPU may drop a frame, never
    /// block the main run loop or let older scenery replace a resized panel.
    func submit(_ raster: Raster, width w: Int, height h: Int, to layer: CALayer) -> Bool {
        guard !failed else { return false }
        if let pending {
            if IOSurfaceGetWidth(pending) != w || IOSurfaceGetHeight(pending) != h || layer !== destination {
                destination = nil
                return false
            }
            return true
        }
        let bytes = raster.pixels.count * MemoryLayout<Ink>.stride
        if source?.length != bytes { source = device.makeBuffer(length:bytes,options:.storageModeShared) }
        guard let source, let slot = acquire(w,h), let command = queue.makeCommandBuffer(),
              let encoder = command.makeComputeCommandEncoder() else {
            failed = true
            return false
        }
        raster.pixels.withUnsafeBytes { data in
            if let base = data.baseAddress { source.contents().copyMemory(from:base,byteCount:bytes) }
        }
        var size = SIMD4<UInt32>(UInt32(raster.width),UInt32(raster.height),UInt32(w),UInt32(h))
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(source,offset:0,index:0)
        encoder.setBytes(&size,length:MemoryLayout.size(ofValue:size),index:1)
        encoder.setTexture(slot.texture,index:0)
        let x = pipeline.threadExecutionWidth
        let y = min(8,pipeline.maxTotalThreadsPerThreadgroup/x)
        encoder.dispatchThreads(MTLSize(width:w,height:h,depth:1),threadsPerThreadgroup:MTLSize(width:x,height:y,depth:1))
        encoder.endEncoding()
        destination = layer
        pending = slot.surface
        command.addCompletedHandler { [weak self] result in
            let success = result.status == .completed
            Task { @MainActor [weak self] in self?.finish(success:success) }
        }
        command.commit()
        return true
    }

    private func finish(success: Bool) {
        defer { pending = nil; destination = nil }
        guard success else { failed = true; return }
        guard let destination, let pending else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        destination.contents = pending
        displayed = pending
        CATransaction.commit()
    }
}
