import AppKit

extension StagedUpdate {
    /// LaunchServices, not a shell or a downloaded helper, starts the new app.
    /// The previous process retains its in-memory game until this returns.
    @MainActor
    public func relaunch(arguments: [String] = []) async throws -> pid_t {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.createsNewApplicationInstance = true
        configuration.addsToRecentItems = false
        configuration.arguments = arguments
        let app = try await NSWorkspace.shared.openApplication(at:destination,configuration:configuration)
        guard app.processIdentifier != ProcessInfo.processInfo.processIdentifier,
              app.bundleIdentifier == Release.bundleIdentifier else { throw UpdateIssue.failedLaunch }
        let deadline = ProcessInfo.processInfo.systemUptime+15
        while !app.isFinishedLaunching && !app.isTerminated && ProcessInfo.processInfo.systemUptime < deadline {
            try? await Task.sleep(for:.milliseconds(100))
        }
        // Allow an immediate startup error (including a refused writer lock)
        // to propagate. Never swap binaries back underneath a live process.
        try? await Task.sleep(for:.milliseconds(500))
        guard !app.isTerminated else { throw UpdateIssue.failedLaunch }
        if !app.isFinishedLaunching {
            // If the just-created application won't quit, retain both bundles.
            // Never delete its predecessor or change a live executable's path.
            _ = app.terminate()
            let end = ProcessInfo.processInfo.systemUptime+5
            while !app.isTerminated && ProcessInfo.processInfo.systemUptime < end {
                try? await Task.sleep(for:.milliseconds(100))
            }
            if !app.isTerminated { throw UpdateIssue.retained(directory) }
            throw UpdateIssue.failedLaunch
        }
        return app.processIdentifier
    }
}
