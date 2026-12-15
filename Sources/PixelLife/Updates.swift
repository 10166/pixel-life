import AppKit
import ReleaseKit
import SwiftUI

/// Shared across saved worlds. The player can check manually even with the timer off.
@MainActor
final class UpdateCenter: ObservableObject {
    enum Phase: Equatable {
        case idle, checking, current, found, downloading(Double), preparing, installing, failed(String)
    }

    private static let enabledKey = "checkGitHubReleases"
    private static let dateKey = "lastSignedReleaseCheck"
    let installed = Installation(info:Bundle.main.infoDictionary ?? [:])
    @Published private(set) var phase = Phase.idle
    @Published private(set) var release: Release?
    @Published private(set) var lastCheck = UserDefaults.standard.object(forKey:dateKey) as? Date
    @Published var automatic = (UserDefaults.standard.object(forKey:enabledKey) as? Bool) ?? true {
        didSet {
            UserDefaults.standard.set(automatic,forKey:Self.enabledKey)
            if !automatic && checkingAutomatically { operation?.cancel() }
        }
    }

    private var scheduler: Task<Void,Never>?
    private var operation: Task<Void,Never>?
    private var checkingAutomatically = false
    var committing: Bool { phase == .preparing || phase == .installing }
    var busy: Bool { operation != nil }
    var version: String { installed?.version ?? "开发版" }
    var menuTitle: String {
        switch phase {
        case .checking: "正在检查更新…"
        case .downloading(let fraction): "正在下载更新 · \(Int(fraction*100))%"
        case .preparing, .installing: "正在更新…"
        default: release.map { "更新至 \($0.version)…" } ?? "检查更新…"
        }
    }

    func schedule(for host: Host) {
        guard !host.options.lab, installed != nil, scheduler == nil else { return }
        scheduler = Task { [weak host, weak self] in
            try? await Task.sleep(for:.seconds(22))
            while !Task.isCancelled {
                if let self, let host, self.automatic, !host.inactive, !host.quitting, !self.busy {
                    let elapsed = -(self.lastCheck?.timeIntervalSinceNow ?? -.infinity)
                    if elapsed >= 86_400 || elapsed < -300 { self.check(for:host,automatic:true) }
                }
                try? await Task.sleep(for:.seconds(3600))
            }
        }
    }

    func suspend() {
        scheduler?.cancel()
        scheduler = nil
        if checkingAutomatically { operation?.cancel() }
    }

    func cancel() {
        if !committing { operation?.cancel() }
    }

    private func errorText(_ error: Error) -> String {
        if let issue = error as? UpdateIssue { return issue.localizedDescription }
        if let error = error as? URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost:
                return "网络已断开。可以继续离线游玩，稍后再试。"
            case .timedOut: return "连接 GitHub 超时，请稍后重试。"
            default: return "暂时无法连接 GitHub，请检查网络后重试。"
            }
        }
        return error.localizedDescription
    }

    func check(for host: Host, automatic background: Bool = false) {
        guard !busy, let installed else { return }
        checkingAutomatically = background
        phase = .checking
        operation = Task { [weak host] in
            defer {
                operation = nil
                checkingAutomatically = false
                host?.updateStatusIcon()
            }
            do {
                let latest = try await GitHubFeed.check()
                try Task.checkCancellation()
                release = latest.succeeds(installed) ? latest : nil
                phase = release == nil ? .current : .found
                lastCheck = Date()
                if host?.options.lab == false {
                    // Recheck on the next launch if an available update hasn't been accepted.
                    UserDefaults.standard.set(release == nil ? lastCheck : nil,forKey:Self.dateKey)
                }
            } catch {
                phase = Task.isCancelled ? (release == nil ? .idle : .found) : .failed(errorText(error))
            }
        }
    }

    func install(for host: Host) {
        guard !busy, !host.options.lab, let release, let installed, release.supported else { return }
        let destination = Bundle.main.bundleURL
        phase = .downloading(0)
        operation = Task {
            var prepared: StagedUpdate?
            defer {
                prepared?.discard()
                operation = nil
                host.updateStatusIcon()
            }
            do {
                try StagedUpdate.preflight(destination,current:installed)
                let bytes = try await GitHubFeed.download(release) { [self] amount in
                    Task { @MainActor in
                        if case .downloading = phase { phase = .downloading(amount) }
                    }
                }
                try Task.checkCancellation()
                phase = .preparing
                let package = try await Task.detached(priority:.utility) {
                    try StagedUpdate(archive:bytes,release:release,replacing:destination,current:installed)
                }.value
                prepared = package
                guard !host.inactive, !host.filmExport.running, host.pendingImpact == nil,
                      !host.quitting, host.targeting == nil, host.inspector?.attachedSheet == nil else {
                    phase = .failed("请在桌面解锁、施法和影片保存完成后再更新。")
                    return
                }
                guard host.storeHealthy, host.lease != nil, host.persist(sync:true) else {
                    phase = .failed("当前河湾没有保存成功，已停止更新。请先检查存档。")
                    return
                }
                phase = .installing
                try package.commit()
                host.releaseForUpdate()
                do {
                    _ = try await package.relaunch()
                } catch {
                    defer { host.recoverAfterUpdate() }
                    if case UpdateIssue.retained = error { throw error }
                    try package.restore()
                    throw UpdateIssue.failedLaunch
                }
                package.discard()
                prepared = nil
                phase = .idle
                NSApp.terminate(nil)
            } catch {
                if case UpdateIssue.retained = error { prepared = nil }
                phase = Task.isCancelled ? .found : .failed(errorText(error))
            }
        }
    }
}

extension Host {
    func openUpdates() {
        preferencesPage = 5
        open(.settings)
        if updates.release == nil { updates.check(for:self) }
    }

    // The final synchronous save drains the serial writer. The old app becomes
    // read-only before the new one can attempt to obtain its own writer lease.
    func releaseForUpdate() {
        quitting = true
        storeHealthy = false
        timer?.invalidate()
        timer = nil
        status?.button?.isEnabled = false
        inspector?.ignoresMouseEvents = true
        panel?.orderOut(nil)
        shortcut.cancelKey(false)
        shortcut.configure(0)
        lease = nil
    }

    func recoverAfterUpdate() {
        do {
            lease = try WriterLease(library.folder)
            storeHealthy = true
        } catch { caution = "更新未完成。存档暂时只读，请重新打开应用。" }
        quitting = false
        status?.button?.isEnabled = true
        inspector?.ignoresMouseEvents = false
        shortcut.configure(prefs.hotKey)
        lastFrame = now
        updateGroundOrder()
        clockTick()
    }
}
