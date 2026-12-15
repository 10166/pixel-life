import Accelerate
import CoreAudio
import Foundation
import os

/// Audio memory never leaves the callback. Keep one peak block energy per
/// animation frame. Contention drops that tiny block instead of waiting on UI.
final class RhythmMeter: Sendable {
    private let peak = OSAllocatedUnfairLock(initialState:Float(-1))

    // Cancelling an in-progress OS prompt invalidates the receiver immediately.
    func cancel() { peak.withLock { $0 = -2 } }
    var cancelled: Bool { peak.withLock { $0 == -2 } }

    func consume(_ mono: UnsafePointer<Float>, count: Int) {
        guard count > 0, peak.withLockIfAvailable({ $0 != -2 }) == true else { return }
        var energy: Float = 0
        vDSP_measqv(mono,1,&energy,vDSP_Length(count))
        guard energy.isFinite && energy >= 0 else { return }
        _ = peak.withLockIfAvailable { [energy] current in
            if current != -2 { current = max(current,min(1,energy)) }
        }
    }

    func read() -> Double? {
        let value = peak.withLock { energy in
            defer { if energy != -2 { energy = -1 } }
            return energy
        }
        return value < 0 ? nil : 10*log10(max(1e-16,Double(value)))
    }
}

enum RhythmState: Sendable {
    case off, requesting, active, unavailable, outputChanged, noSignal

    var engaged: Bool { self == .requesting || self == .active }
    var message: String {
        switch self {
        case .off: "跟随其他应用的声音起舞。只在本次开启，不保存或上传音频。"
        case .requesting: "正在连接系统声音。你可以随时取消。"
        case .active: "正在跟随系统声音，包括通话。可从菜单栏随时关闭。"
        case .unavailable: "未能接入系统声音。请检查系统录音权限，或使用本地音乐。"
        case .outputChanged: "输出设备或格式已变更，联动已停止。需要时可重新开启。"
        case .noSignal: "暂时收不到系统声音，已停止联动。也可以选择本地音乐。"
        }
    }
}

@MainActor
protocol RhythmSource: AnyObject {
    func start(_ meter: RhythmMeter, report: @escaping @MainActor @Sendable (RhythmState) -> Void)
    func stop()
}

/// Only created after the player confirms. This is a private input-only
/// aggregate, with no speaker, microphone, routing or volume controls.
@available(macOS 14.2,*)
@MainActor
final class SystemRhythm: RhythmSource {
    private let device = PrivateTap()

    func start(_ meter: RhythmMeter, report: @escaping @MainActor @Sendable (RhythmState) -> Void) {
        device.start(meter,report:report)
    }

    func stop() { device.stop() }
    deinit { device.stop() }
}

@available(macOS 14.2,*)
private final class PrivateTap: @unchecked Sendable {
    // All HAL resources are owned exclusively by this serial queue. In
    // particular a permission prompt cannot stall a frame or race teardown.
    private let queue = DispatchQueue(label:"com.pixel-life.weibay.rhythm",qos:.userInitiated)
    private var tap: AudioObjectID = 0
    private var aggregate: AudioObjectID = 0
    private var io: AudioDeviceIOProcID?
    private var running = false
    private let system = AudioObjectID(kAudioObjectSystemObject)
    private var listeners: [(AudioObjectID,AudioObjectPropertyAddress,AudioObjectPropertyListenerBlock)] = []

    private enum Fault: Error { case hardware }
    private func require(_ code: OSStatus) throws {
        if code != noErr { throw Fault.hardware }
    }
    private func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector:selector,mScope:kAudioObjectPropertyScopeGlobal,
                                   mElement:kAudioObjectPropertyElementMain)
    }

    private func ownProcess() -> [AudioObjectID] {
        var selector = address(kAudioHardwarePropertyTranslatePIDToProcessObject)
        var id = AudioObjectID(kAudioObjectUnknown)
        var bytes = UInt32(MemoryLayout.size(ofValue:id))
        var pid = getpid()
        let result = AudioObjectGetPropertyData(system,&selector,UInt32(MemoryLayout<pid_t>.size),&pid,&bytes,&id)
        return result == noErr && id != kAudioObjectUnknown ? [id] : []
    }

    func start(_ meter: RhythmMeter, report: @escaping @MainActor @Sendable (RhythmState) -> Void) {
        queue.async { [self] in
            do {
                guard !meter.cancelled else { return }
                try open(meter)
                if meter.cancelled { close(); return }
                try observe(system,kAudioHardwarePropertyDefaultOutputDevice,report)
                try observe(tap,kAudioTapPropertyFormat,report)
                Task { @MainActor in report(.active) }
            } catch {
                close()
                Task { @MainActor in report(.unavailable) }
            }
        }
    }

    private func observe(_ object: AudioObjectID, _ selector: AudioObjectPropertySelector,
                         _ report: @escaping @MainActor @Sendable (RhythmState) -> Void) throws {
        var property = address(selector)
        let changed: AudioObjectPropertyListenerBlock = { [weak self] _,_ in
            guard let self, self.running else { return }
            self.close()
            Task { @MainActor in report(.outputChanged) }
        }
        try require(AudioObjectAddPropertyListenerBlock(object,&property,queue,changed))
        listeners.append((object,property,changed))
    }

    private func open(_ meter: RhythmMeter) throws {
        dispatchPrecondition(condition:.onQueue(queue))
        let description = CATapDescription(monoGlobalTapButExcludeProcesses:ownProcess())
        description.name = "一寸文明 · 系统节拍"
        description.isPrivate = true
        description.muteBehavior = .unmuted
        try require(AudioHardwareCreateProcessTap(description,&tap))
        var format = AudioStreamBasicDescription()
        var size = UInt32(MemoryLayout.size(ofValue:format))
        var property = address(kAudioTapPropertyFormat)
        try require(AudioObjectGetPropertyData(tap,&property,0,nil,&size,&format))
        guard format.mFormatID == kAudioFormatLinearPCM,
              format.mFormatFlags & kAudioFormatFlagIsFloat != 0,
              format.mBitsPerChannel == 32,format.mChannelsPerFrame == 1 else { throw Fault.hardware }

        let device: [String:Any] = [
            kAudioAggregateDeviceNameKey:description.name,
            kAudioAggregateDeviceUIDKey:UUID().uuidString,
            kAudioAggregateDeviceIsPrivateKey:true,
            kAudioAggregateDeviceIsStackedKey:false,
            kAudioAggregateDeviceTapListKey:[[kAudioSubTapUIDKey:description.uuid.uuidString]],
            kAudioAggregateDeviceTapAutoStartKey:true
        ]
        try require(AudioHardwareCreateAggregateDevice(device as CFDictionary,&aggregate))
        try require(AudioDeviceCreateIOProcIDWithBlock(&io,aggregate,nil) { _,input,_,_,_ in
            guard input.pointee.mNumberBuffers == 1 else { return }
            let block = input.pointee.mBuffers
            guard block.mNumberChannels == 1, let bytes = block.mData else { return }
            meter.consume(bytes.assumingMemoryBound(to:Float.self),count:Int(block.mDataByteSize)/4)
        })
        guard let io, !meter.cancelled else { throw Fault.hardware }
        try require(AudioDeviceStart(aggregate,io))
        running = true
    }

    func stop() { queue.async { [self] in close() } }
    private func close() {
        dispatchPrecondition(condition:.onQueue(queue))
        let wasRunning = running
        running = false
        for (object,property,listener) in listeners {
            var item = property
            AudioObjectRemovePropertyListenerBlock(object,&item,queue,listener)
        }
        listeners.removeAll()
        if let io {
            if wasRunning { AudioDeviceStop(aggregate,io) }
            AudioDeviceDestroyIOProcID(aggregate,io)
            self.io = nil
        }
        if aggregate != 0 {
            AudioHardwareDestroyAggregateDevice(aggregate)
            aggregate = 0
        }
        if tap != 0 {
            AudioHardwareDestroyProcessTap(tap)
            tap = 0
        }
    }
}
