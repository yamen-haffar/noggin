// THE CONDUCTOR. Wires everything together:
// tracker (eyes) -> stats (notebook) -> pet (body + brain),
// plus the menu bar icon, the right-click menu, focus/break sessions and the panel.
import AppKit
import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let stats = StatsStore()
    let session = SessionModel()
    private var tracker: ActivityTracker!
    private var petWindow: PetWindowController!
    private var statusItem: NSStatusItem!
    private let popover = NSPopover()
    private var sampleTimer: Timer?
    private var lastSample = Date()
    private var lastKind: ActivityKind = .neutral
    private var lastCaught = Date.distantPast
    private var petHidden = false
    private var hiddenUntil: Date?

    static let focusMinutes = 25.0
    static let breakMinutes = 5.0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .aqua)   // light mode only
        tracker = ActivityTracker(lists: stats.loadLists())

        petWindow = PetWindowController()
        petWindow.menu = makeMenu()
        petWindow.onTap = { [weak self] in self?.handleTap() }
        petWindow.onDoubleTap = { [weak self] in self?.showPanel() }

        stats.onNewDay = { [weak self] day in
            self?.petWindow.say("yesterday: \(formatDuration(day.work)) work, \(formatDuration(day.waste)) wasted", seconds: 8)
        }

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.title = "🧠"
        statusItem.menu = makeMenu()
        popover.behavior = .transient

        syncPet()
        petWindow.start()
        petWindow.say("hi, i'm Noggin 🧠", seconds: 5)

        sampleTimer = Timer.scheduledTimer(withTimeInterval: 3, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        stats.save()
    }

    // MARK: - Every 3 seconds: look, score, update the pet

    private func sample() {
        let now = Date()
        let dt = min(now.timeIntervalSince(lastSample), 10)
        lastSample = now
        let idle = ActivityTracker.secondsSinceLastInput()
        petWindow.userIdle = idle

        if let until = hiddenUntil, now >= until { setHidden(false) }
        if let end = session.end, now >= end { finishSession(completed: true) }

        guard !stats.paused else { syncPet(); return }
        guard let s = tracker.sample(idleSeconds: idle, idleThreshold: 60) else { syncPet(); return }

        let kind: ActivityKind = session.kind == .rest ? .idle : s.kind   // breaks never count against you
        stats.record(kind, seconds: dt, inFocus: session.kind == .focus)
        stats.nowLabel = s.label
        stats.nowKind = s.kind
        if s.kind == .waste && lastKind != .waste { caught(s.label) }
        if s.kind != .idle { lastKind = s.kind }
        syncPet()
    }

    private func syncPet() {
        petWindow.pet.health = stats.health
        petWindow.pet.energy = stats.energy
        petWindow.pet.inFocus = session.kind == .focus
    }

    /// "Caught you": you just switched to a time-waster.
    private func caught(_ label: String) {
        guard session.kind != .rest, Date().timeIntervalSince(lastCaught) > 90 else { return }
        lastCaught = Date()
        let lines = session.kind == .focus
            ? ["we said FOCUS… \(label)? 😤", "nope. not during focus 🙅", "close \(label). now. 😐"]
            : ["really? \(label)? 😐", "\(label)… again?", "my brain cells… 😵‍💫", "is this work? 🤨"]
        petWindow.react(lines.randomElement()!)
    }

    /// Single tap: a reaction + a quick status line.
    private func handleTap() {
        if petWindow.isAsleep {
            petWindow.wake()
            petWindow.say("huh? oh hi 😪")
            return
        }
        let d = stats.today
        let line: String
        switch petWindow.pet.mood {
        case .happy: line = "we're cooking 🔥 \(formatDuration(d.work)) of work today"
        case .okay: line = "doing alright. \(formatDuration(d.work)) work, \(formatDuration(d.waste)) wasted"
        case .tired: line = "so tired… break? 🥱 energy \(Int(stats.energy))%"
        case .sick: line = "i feel sick… \(formatDuration(d.waste)) wasted today 🤢"
        case .sleeping: line = "resting… 😴"
        case .shocked: line = "don't touch me, i'm judging 😐"
        }
        petWindow.hop()
        petWindow.say(line, seconds: 4.5)
    }

    // MARK: - Focus & break sessions

    @objc func startFocus() {
        session.kind = .focus
        session.end = Date().addingTimeInterval(Self.focusMinutes * 60)
        petWindow.say("focus mode ON 💪 25 min, let's go", seconds: 4)
        syncPet()
    }

    @objc func startBreak() {
        session.kind = .rest
        session.end = Date().addingTimeInterval(Self.breakMinutes * 60)
        petWindow.startRest()
        petWindow.say("break time. napping with you 😴", seconds: 4)
        syncPet()
    }

    @objc func endSessionAction() {
        finishSession(completed: false)
    }

    private func finishSession(completed: Bool) {
        let kind = session.kind
        session.kind = .none
        session.end = nil
        switch kind {
        case .focus:
            if completed {
                stats.addHealth(10)
                petWindow.hop()
                petWindow.say("focus done! +10 brain health 🎉", seconds: 6)
            } else {
                petWindow.say("focus ended early. next time 💪")
            }
        case .rest:
            petWindow.endRest()
            if completed {
                stats.energy = 100
                petWindow.say("refreshed ⚡️ back to it", seconds: 5)
            } else {
                petWindow.say("ok, back to work")
            }
        case .none:
            break
        }
        syncPet()
    }

    // MARK: - Double tap panel

    @objc func showPanelAction() { showPanel() }

    private func showPanel() {
        if popover.isShown { popover.performClose(nil); return }
        let panel = PanelView(
            stats: stats,
            session: session,
            startFocus: { [weak self] in self?.startFocus(); self?.popover.performClose(nil) },
            startBreak: { [weak self] in self?.startBreak(); self?.popover.performClose(nil) },
            endSession: { [weak self] in self?.endSessionAction() }
        )
        let controller = NSHostingController(rootView: panel)
        controller.sizingOptions = .preferredContentSize
        popover.contentViewController = controller
        NSApp.activate()
        if petHidden, let button = statusItem.button {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        } else {
            popover.show(relativeTo: petWindow.inputView.bounds, of: petWindow.inputView, preferredEdge: .maxY)
        }
    }

    // MARK: - Menus (menu bar 🧠 and right-click on the pet)

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        menu.delegate = self
        menuNeedsUpdate(menu)
        return menu
    }

    /// Rebuilt every time a menu opens, so titles and checkmarks are always current.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        func add(_ title: String, _ action: Selector, on: Bool = false) {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.target = self
            item.state = on ? .on : .off
            menu.addItem(item)
        }
        add("Show stats", #selector(showPanelAction))
        switch session.kind {
        case .none:
            add("Start 25-min focus", #selector(startFocus))
            add("Take a 5-min break", #selector(startBreak))
        case .focus:
            add("End focus (\(session.remaining()) left)", #selector(endSessionAction))
        case .rest:
            add("End break (\(session.remaining()) left)", #selector(endSessionAction))
        }
        menu.addItem(.separator())
        add("Pause tracking", #selector(togglePause), on: stats.paused)
        add(petHidden ? "Show Noggin" : "Hide for 1 hour", #selector(toggleHide))
        add("Bring Noggin back to this screen", #selector(bringBack))
        add("Open at login", #selector(toggleLogin), on: SMAppService.mainApp.status == .enabled)
        add("Edit work / waste lists…", #selector(editLists))
        add("Reload lists", #selector(reloadLists))
        menu.addItem(.separator())
        add("Quit Noggin", #selector(quit))
    }

    @objc func togglePause() {
        stats.paused.toggle()
        stats.nowLabel = stats.paused ? "paused" : "…"
        petWindow.say(stats.paused ? "tracking paused ⏸" : "tracking back on 👀")
    }

    @objc func toggleHide() { setHidden(!petHidden) }

    @objc func bringBack() {
        if petHidden { setHidden(false) }
        petWindow.resetPosition()
        petWindow.say("i'm back 👋")
    }

    private func setHidden(_ hidden: Bool) {
        petHidden = hidden
        hiddenUntil = hidden ? Date().addingTimeInterval(3600) : nil
        petWindow.setHidden(hidden)
    }

    @objc func toggleLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            petWindow.say("couldn't change the login setting 😕")
        }
    }

    @objc func editLists() {
        _ = stats.loadLists()   // makes sure the file exists
        let textEdit = URL(fileURLWithPath: "/System/Applications/TextEdit.app")
        NSWorkspace.shared.open([stats.listsURL], withApplicationAt: textEdit, configuration: NSWorkspace.OpenConfiguration())
    }

    @objc func reloadLists() {
        tracker.lists = stats.loadLists()
        petWindow.say("lists reloaded ✅")
    }

    @objc func quit() {
        stats.save()
        NSApp.terminate(nil)
    }
}
