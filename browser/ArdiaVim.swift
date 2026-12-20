import Cocoa

let browser = "com.ardia.browser"
var tap: CFMachPort?
var target: pid_t = 0

func readAX(_ element: AXUIElement, _ key: String) -> CFTypeRef? {
    var value: CFTypeRef?
    AXUIElementSetMessagingTimeout(element, 0.06)
    guard AXUIElementCopyAttributeValue(element, key as CFString, &value) == .success else { return nil }
    return value
}

func inCommandBar() -> Bool {
    let app = AXUIElementCreateApplication(target)
    guard let focus = readAX(app, "AXFocusedUIElement"),
          CFGetTypeID(focus) == AXUIElementGetTypeID() else { return false }
    let field = focus as! AXUIElement
    guard readAX(field, "AXRole") as? String == "AXTextField",
          let title = readAX(field, "AXTitle") as? String,
          ["Search or enter address", "Search privately or enter address", "Search Tabs", "Search Bookmarks", "Search History"].contains(title),
          let parent = readAX(field, "AXParent") else { return false }
    let group = parent as! AXUIElement
    guard readAX(group, "AXRole") as? String == "AXGroup",
          let window = readAX(group, "AXParent") else { return false }
    return readAX(window as! AXUIElement, "AXRole") as? String == "AXWindow"
}

func remap(_ proxy: CGEventTapProxy, _ type: CGEventType, _ e: CGEvent, _ info: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    defer { if type == .tapDisabledByTimeout, let tap { CGEvent.tapEnable(tap: tap, enable: true) } }
    let original = Unmanaged.passUnretained(e)
    guard type == .keyDown, e.flags.intersection([.maskControl,.maskCommand,.maskShift,.maskAlternate,.maskSecondaryFn]) == .maskControl else { return original }
    let key = e.getIntegerValueField(.keyboardEventKeycode)
    guard (key == 38 || key == 40), inCommandBar(),
          let arrow = CGEvent(keyboardEventSource: nil, virtualKey: key == 38 ? 125 : 126, keyDown: true),
          let up = CGEvent(keyboardEventSource: nil, virtualKey: key == 38 ? 125 : 126, keyDown: false) else { return original }
    for ev in [arrow,up] {
        ev.flags = [.maskNumericPad,.maskSecondaryFn]
        ev.tapPostEvent(proxy)
    }
    return nil
}

func attach() {
    let pid = NSRunningApplication.runningApplications(withBundleIdentifier: browser).first?.processIdentifier ?? 0
    if target == pid, let tap, CFMachPortIsValid(tap) { return }
    if let old = tap { CFMachPortInvalidate(old); tap = nil }
    target = pid
    guard pid != 0, AXIsProcessTrusted(),
          let port = CGEvent.tapCreateForPid(pid:pid,place:.headInsertEventTap,options:.defaultTap,eventsOfInterest:1<<CGEventType.keyDown.rawValue,callback:remap,userInfo:nil) else { return }
    tap = port
    CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil,port,0), .commonModes)
    CGEvent.tapEnable(tap:port,enable:true)
}
attach()
if CommandLine.arguments.contains("--check") {
    print("Accessibility", AXIsProcessTrusted(), "Ardia tap", tap != nil, "command bar", inCommandBar())
    exit(0)
}
for event in [NSWorkspace.didLaunchApplicationNotification,NSWorkspace.didActivateApplicationNotification,NSWorkspace.didTerminateApplicationNotification] {
    _ = NSWorkspace.shared.notificationCenter.addObserver(forName:event,object:nil,queue:.main) { n in
        if (n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.bundleIdentifier == browser { attach() }
    }
}
RunLoop.main.run()
