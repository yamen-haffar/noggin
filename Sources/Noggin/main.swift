// Entry point. Starts the app with no Dock icon (an "accessory" app),
// hands control to AppDelegate, then runs forever.
import AppKit

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
