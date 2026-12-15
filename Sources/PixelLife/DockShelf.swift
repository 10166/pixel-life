import AppKit
import ApplicationServices

/// The horizontal part of the Dock that can actually support the strip.
/// Coordinates are global AppKit points, including on displays left of or below the primary one.
struct DockShelf: Equatable {
    var left, right, top: CGFloat
    var width: CGFloat { right - left }
    var center: CGFloat { (left + right) / 2 }

    /// Find the Dock's click region, not its window bounds. On some systems the
    /// Dock owns a transparent window that covers the entire display. No mouse
    /// event is sent, no pixels are read, and no icon is examined.
    static func measure(screen: CGRect, visible: CGRect, scale: CGFloat,
                        hit: (CGPoint) -> Bool) -> DockShelf? {
        let height = visible.minY - screen.minY
        guard height >= 16, height < screen.height / 2, scale >= 1 else { return nil }
        let row = screen.minY + height * 0.48
        let pixel = 1 / scale
        let probes = [visible.midX, visible.minX + height, visible.maxX - height]
        guard let middle = probes.first(where:{ hit(CGPoint(x:$0,y:row)) }) else { return nil }

        func boundary(from inside: CGFloat, toward outside: CGFloat, test: (CGFloat) -> Bool) -> CGFloat {
            var a = inside, b = outside
            while abs(a-b) > pixel / 2 {
                let m = (a+b) * 0.5
                if test(m) { a = m } else { b = m }
            }
            return ((a+b) * 0.5 * scale).rounded() / scale
        }

        guard !hit(CGPoint(x:middle,y:visible.minY+4)) else { return nil }
        let y = boundary(from:row,toward:visible.minY+4) { hit(CGPoint(x:middle,y:$0)) }
        guard abs(y-visible.minY) <= min(12,height*0.3) else { return nil }
        let test = { (x: CGFloat) in hit(CGPoint(x:x,y:row)) }
        let left = boundary(from:middle,toward:visible.minX,test:test)
        let right = boundary(from:middle,toward:visible.maxX,test:test)
        guard right-left >= 48, right-left < visible.width-1 else { return nil }
        // WindowServer can include a transparent lip. Tuck the last pixel
        // under the glass and leave the rounded shoulders of the Dock free.
        var result = trimmed(left:left,right:right,top:min(y,visible.minY-1)-pixel,height:height)
        let checkY = result.top
        let mid = result.center
        guard hit(CGPoint(x:mid,y:checkY)) else { return nil }
        if !hit(CGPoint(x:result.left,y:checkY)) {
            result.left = boundary(from:mid,toward:result.left) { hit(CGPoint(x:$0,y:checkY)) } + pixel
        }
        if !hit(CGPoint(x:result.right,y:checkY)) {
            result.right = boundary(from:mid,toward:result.right) { hit(CGPoint(x:$0,y:checkY)) } - pixel
        }
        return result.width > 32 ? result : nil
    }

    static func trimmed(left: CGFloat, right: CGFloat, top: CGFloat, height: CGFloat) -> DockShelf {
        let shoulder = min((right-left)*0.10,height*0.26).rounded(.up)
        return DockShelf(left:left+shoulder,right:right-shoulder,top:top)
    }
}

@MainActor
final class DockTracker {
    private var screenID: UInt32?
    private var bounds = CGRect.null
    private var available = CGRect.null
    private var current: DockShelf?
    private var pending: DockShelf?
    private var lastCheck = -Double.infinity
    private var measured = false

    func reset() {
        screenID = nil
    }

    func shelf(for screen: NSScreen, live: Bool, now: Double) -> DockShelf? {
        let frame = screen.frame, visible = screen.visibleFrame
        let reserve = visible.minY - frame.minY
        if screenID != screen.displayID || bounds != frame || available != visible {
            screenID = screen.displayID
            bounds = frame
            available = visible
            current = nil
            pending = nil
            lastCheck = -Double.infinity
            measured = false
        }
        guard now-lastCheck >= 1 else { return current }
        lastCheck = now
        if reserve < 16 {
            // An auto-hidden Dock may slide over the strip. Keep its reveal
            // region entirely clear and retain the original side-Dock layout.
            if current == nil, visible.width >= frame.width-2 {
                current = estimate(hidden:true)
            }
            return current
        }
        if !live, current != nil { return current }
        // A magnified icon mustn't resize the world underneath the pointer.
        let pointer = NSEvent.mouseLocation
        let hovering = frame.contains(pointer) && pointer.y <= visible.minY+16
        if hovering && current != nil { pending = nil; return current }
        var next: DockShelf?
        if !hovering, let dock = NSRunningApplication.runningApplications(withBundleIdentifier:"com.apple.dock").first {
            let pid = dock.processIdentifier
            var owners = [Int:Bool]()
            next = DockShelf.measure(screen:frame,visible:visible,scale:screen.backingScaleFactor) { point in
                let number = NSWindow.windowNumber(at:point,belowWindowWithWindowNumber:0)
                guard number > 0 else { return false }
                if let known = owners[number] { return known }
                let info = CGWindowListCopyWindowInfo(.optionIncludingWindow,CGWindowID(number)) as? [[String:Any]]
                let matches = info?.first?[kCGWindowOwnerPID as String] as? pid_t == pid &&
                    info?.first?[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.dockWindow))
                owners[number] = matches
                return matches
            }
            if next == nil { next = aggregateFrame(of:pid, height:reserve) }
        }
        guard let next else {
            pending = nil
            if current == nil { current = estimate(hidden:false) }
            return current
        }
        // Ignore intermediate frames during an insertion, resize or Dock restart.
        if !measured || next == pending {
            current = next
            measured = true
            pending = nil
        } else {
            pending = next == current ? nil : next
        }
        return current
    }

    // Only available to an already trusted process. Never request this permission.
    // Read the rectangle of the list itself and stop before any individual item.
    private func aggregateFrame(of pid: pid_t, height: CGFloat) -> DockShelf? {
        guard AXIsProcessTrusted(), let primary = NSScreen.screens.first else { return nil }
        let dock = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(dock,0.05)
        func value(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
            var result: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element,key as CFString,&result) == .success else { return nil }
            return result
        }
        guard let children = value(dock,kAXChildrenAttribute) as? [AXUIElement],
              let list = children.first(where:{ value($0,kAXRoleAttribute) as? String == kAXListRole }),
              let position = value(list,kAXPositionAttribute), let size = value(list,kAXSizeAttribute),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID() else { return nil }
        var origin = CGPoint.zero, extent = CGSize.zero
        guard AXValueGetValue(position as! AXValue,.cgPoint,&origin),
              AXValueGetValue(size as! AXValue,.cgSize,&extent),
              extent.width >= 48, extent.width < available.width, abs(extent.height-height) < 18,
              origin.x >= available.minX, origin.x+extent.width <= available.maxX else { return nil }
        let top = primary.frame.maxY-origin.y
        let parked = abs(top-bounds.minY) <= 1
        guard parked || abs(top-available.minY) <= 12 else { return nil }
        return .trimmed(left:origin.x,right:origin.x+extent.width,
                        top:parked ? available.minY-2 : min(top-0.5,available.minY-1.5),height:height)
    }

    // During transitions or if WindowServer withholds the region, conservatively
    // estimate a centered width from counts. Never use the display width as a Dock width.
    private func estimate(hidden: Bool) -> DockShelf? {
        let defaults = UserDefaults.standard.persistentDomain(forName:"com.apple.dock") ?? [:]
        if hidden {
            guard defaults["autohide"] as? Bool == true,
                  (defaults["orientation"] as? String ?? "bottom") == "bottom" else { return nil }
        }
        let reserve = available.minY-bounds.minY
        let tile = (defaults["tilesize"] as? NSNumber)?.doubleValue ?? 64
        let pitch = max(12,min(128,hidden ? tile : min(tile*1.06,(reserve-6)*0.80)))
        func count(_ name: String) -> Int { (defaults[name] as? [Any])?.count ?? 0 }
        let recent = defaults["show-recents"] as? Bool == false ? 0 : count("recent-apps")
        let items = 2 + count("persistent-apps") + count("persistent-others") + recent
        let width = min(available.width*0.94,defaults.isEmpty ? available.width*0.4 : pitch*CGFloat(items))
        return DockShelf(left:available.midX-width/2,right:available.midX+width/2,top:available.minY+(hidden ? 2 : -2))
    }
}
