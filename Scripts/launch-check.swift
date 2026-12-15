import AppKit
import Foundation

// Start the packaged app by URL (LaunchServices), not by running its executable.
// Never ask for access to the test volume from a separately launched process.
let path = CommandLine.arguments.dropFirst().first ?? "build/一寸文明.app"
let url = URL(fileURLWithPath:path,isDirectory:true).standardizedFileURL
let config = NSWorkspace.OpenConfiguration()
config.activates = false
config.createsNewApplicationInstance = true
config.addsToRecentItems = false
config.arguments = ["--probe","--launch-check","--duration","3.0"]
let before = NSWorkspace.shared.frontmostApplication?.processIdentifier
let pid: pid_t = await withCheckedContinuation { completion in
    NSWorkspace.shared.openApplication(at:url,configuration:config) { app, error in
        if let error { print("FAIL LaunchServices · \(error.localizedDescription)") }
        completion.resume(returning:app?.processIdentifier ?? 0)
    }
}
guard pid>0, let process = NSRunningApplication(processIdentifier:pid) else { exit(1) }
let identifier = process.bundleIdentifier
let start = ProcessInfo.processInfo.systemUptime
var sampled = false
var active = false
while !process.isTerminated && ProcessInfo.processInfo.systemUptime - start < 12 {
    active = active || process.isActive
    if process.isFinishedLaunching && process.activationPolicy == .accessory { sampled = true }
    try await Task.sleep(for:.milliseconds(60))
}
let elapsed = ProcessInfo.processInfo.systemUptime - start
let same = before == NSWorkspace.shared.frontmostApplication?.processIdentifier
guard identifier == "com.pixel-life.weibay", sampled && process.isTerminated,
      !active && elapsed >= 2.6 else {
    print("FAIL LaunchServices · finished \(sampled), active \(active), quit \(process.isTerminated), lifetime \(elapsed)")
    exit(1)
}
print("PASS LaunchServices · accessory, no activation, timed exit, prior frontmost unchanged=\(same)")
