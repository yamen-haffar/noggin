// THE EYES ON YOUR WORK.
// Every few seconds the app asks macOS: "which app is in front?"
// If it's a browser, it also asks the browser for the current website.
// Then it sorts that into work / waste / neutral / idle using your lists.
// Nothing is sent anywhere: it all stays on this Mac.
import AppKit

enum ActivityKind: String, Codable {
    case work, waste, neutral, idle
}

struct ActivitySample {
    let kind: ActivityKind
    let label: String
}

/// Your personal lists. Saved as lists.json so you can edit them.
struct ActivityLists: Codable {
    var workApps: [String]
    var wasteApps: [String]
    var workSites: [String]
    var wasteSites: [String]

    static let defaults = ActivityLists(
        workApps: [
            "com.apple.dt.Xcode", "com.microsoft.VSCode", "com.todesktop.230313mzl4w4u92",
            "com.apple.Terminal", "com.googlecode.iterm2", "notion.id",
            "com.apple.iWork.Pages", "com.apple.iWork.Numbers", "com.apple.iWork.Keynote",
            "com.microsoft.Word", "com.microsoft.Excel", "com.microsoft.Powerpoint",
            "com.figma.Desktop", "com.anthropic.claudefordesktop", "com.openai.chat",
        ],
        wasteApps: [
            "com.apple.TV", "com.valvesoftware.steam", "com.hnc.Discord",
        ],
        workSites: [
            "docs.google.com", "drive.google.com", "github.com", "claude.ai", "chatgpt.com",
            "notion.so", "figma.com", "stackoverflow.com", "torontomu.ca", "d2l.com",
            "admin.shopify.com", "vercel.com", "colab.research.google.com",
        ],
        wasteSites: [
            "netflix.com", "youtube.com", "tiktok.com", "instagram.com", "x.com", "twitter.com",
            "reddit.com", "twitch.tv", "facebook.com", "primevideo.com", "disneyplus.com", "crave.ca",
        ]
    )
}

@MainActor
final class ActivityTracker {
    var lists: ActivityLists
    private var scripts: [String: NSAppleScript] = [:]

    /// Browsers we know how to ask for the current tab's address.
    private let browsers: [String: String] = [
        "com.apple.Safari": "Safari",
        "com.google.Chrome": "Google Chrome",
        "com.brave.Browser": "Brave Browser",
        "com.microsoft.edgemac": "Microsoft Edge",
        "company.thebrowser.Browser": "Arc",
        "com.vivaldi.Vivaldi": "Vivaldi",
    ]

    init(lists: ActivityLists) {
        self.lists = lists
    }

    /// Seconds since your last key press, click or mouse move.
    static func secondsSinceLastInput() -> Double {
        let anyInput = CGEventType(rawValue: ~0)!
        return CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
    }

    /// Returns nil when Noggin itself is in front (so clicking the pet doesn't count).
    func sample(idleSeconds: Double, idleThreshold: Double) -> ActivitySample? {
        if idleSeconds > idleThreshold { return ActivitySample(kind: .idle, label: "away") }
        guard let app = NSWorkspace.shared.frontmostApplication else { return nil }
        if app.processIdentifier == ProcessInfo.processInfo.processIdentifier { return nil }

        let bundleID = app.bundleIdentifier ?? ""
        let name = app.localizedName ?? bundleID

        if let host = currentHost(browserBundleID: bundleID) {
            if matches(host: host, in: lists.wasteSites) { return ActivitySample(kind: .waste, label: host) }
            if matches(host: host, in: lists.workSites) { return ActivitySample(kind: .work, label: host) }
            return ActivitySample(kind: .neutral, label: host)
        }
        if matchesApp(bundleID: bundleID, name: name, in: lists.wasteApps) { return ActivitySample(kind: .waste, label: name) }
        if matchesApp(bundleID: bundleID, name: name, in: lists.workApps) { return ActivitySample(kind: .work, label: name) }
        return ActivitySample(kind: .neutral, label: name)
    }

    /// Asks the browser (via AppleScript) for the front tab's URL and returns its host.
    /// macOS shows a one-time "allow Noggin to control Safari/Chrome?" prompt.
    private func currentHost(browserBundleID: String) -> String? {
        guard let appName = browsers[browserBundleID] else { return nil }
        let script: NSAppleScript
        if let cached = scripts[browserBundleID] {
            script = cached
        } else {
            let source = browserBundleID == "com.apple.Safari"
                ? "tell application \"Safari\" to return URL of front document"
                : "tell application \"\(appName)\" to return URL of active tab of front window"
            guard let made = NSAppleScript(source: source) else { return "browser" }
            scripts[browserBundleID] = made
            script = made
        }
        var error: NSDictionary?
        guard let urlString = script.executeAndReturnError(&error).stringValue,
              let host = URL(string: urlString)?.host?.lowercased() else { return "browser" }
        return host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
    }

    private func matches(host: String, in list: [String]) -> Bool {
        list.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    private func matchesApp(bundleID: String, name: String, in list: [String]) -> Bool {
        list.contains { $0 == bundleID || $0.lowercased() == name.lowercased() }
    }
}
