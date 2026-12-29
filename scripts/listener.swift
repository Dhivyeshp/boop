import AppKit
// For the keyboard test in the build: swiftc scripts/listener.swift -o listener && ./listener heard.txt
// An ordinary app with a window, which writes down how many keys it got.
let app = NSApplication.shared
app.setActivationPolicy(.regular)
let window = NSWindow(contentRect: CGRect(x: 60, y: 200, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
window.makeKeyAndOrderFront(nil)
var heard = 0
let file = URL(fileURLWithPath: CommandLine.arguments[1])
try? "0".write(to: file, atomically: true, encoding: .utf8)
let monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { _ in
    heard += 1
    try? "\(heard)".write(to: file, atomically: true, encoding: .utf8)
    return nil
}
DispatchQueue.main.async { app.activate(ignoringOtherApps: true) }
app.run()
