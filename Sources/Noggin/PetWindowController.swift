// THE GLASS + THE CLOCK + THE BRAIN.
// - A see-through window that floats above every app (the "glass").
// - A clock that ticks 60 times a second (the "heartbeat").
// - Simple rules that pick what the pet does next (the "brain").
// Only the pet itself catches clicks; everywhere else, clicks go through.
import AppKit
import SwiftUI

/// A window that never steals focus from the app you're using.
final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class PetWindowController {
    static let size = NSSize(width: 240, height: 190)
    /// Where the brain sits inside the window (bottom-centre). Only this area is clickable.
    static let brainRect = NSRect(x: 70, y: 0, width: 100, height: 100)

    let pet = PetModel()
    let panel: PetPanel
    let inputView = InputView(frame: PetWindowController.brainRect)
    var menu: NSMenu?
    var onTap: (() -> Void)?
    var onDoubleTap: (() -> Void)?
    var userIdle: Double = 0

    private(set) var position = NSPoint.zero   // bottom-left of the window, in screen points
    private(set) var isDragging = false
    private var vy: Double = 0                 // vertical speed (for falling / hopping)
    private var targetX: Double?
    private var time: Double = 0
    private var nextDecision: Double = 1
    private var sleepUntil: Double = 0
    private var reactUntil: Double = 0
    private var bubbleUntil: Double = 0
    private var nextBlink: Double = 2
    private var blinkUntil: Double = 0
    private var resting = false
    /// Set when you drop the pet somewhere up high: it stays there instead of falling.
    private var perchY: Double?
    private var timer: Timer?
    private var lastTick = CACurrentMediaTime()

    init() {
        panel = PetPanel(
            contentRect: NSRect(origin: .zero, size: Self.size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.level = .floating
        panel.hidesOnDeactivate = false
        panel.isMovable = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let container = NSView(frame: NSRect(origin: .zero, size: Self.size))
        let host = NSHostingView(rootView: PetRootView(pet: pet))
        host.frame = container.bounds
        host.autoresizingMask = [.width, .height]
        container.addSubview(host)
        container.addSubview(inputView)
        panel.contentView = container
        inputView.owner = self

        // Start at the top-middle of the screen and drop in.
        let screen = Self.screenFrame(for: nil)
        position = NSPoint(x: screen.midX - Self.size.width / 2, y: screen.maxY - Self.size.height)
        panel.setFrameOrigin(position)
    }

    func start() {
        panel.orderFrontRegardless()
        lastTick = CACurrentMediaTime()
        let t = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    // MARK: - Things the rest of the app can ask the pet to do

    func say(_ text: String, seconds: Double = 4) {
        pet.bubble = text
        bubbleUntil = time + seconds
    }

    func react(_ text: String) {
        say(text, seconds: 4.5)
        guard pet.action != .dragged else { return }
        pet.action = .react
        reactUntil = time + 3.5
    }

    func hop() {
        guard pet.action != .dragged, pet.action != .falling else { return }
        vy = 420
        pet.action = .falling
    }

    var isAsleep: Bool { pet.action == .sleep }

    func wake() {
        guard pet.action == .sleep else { return }
        pet.action = .idle
        nextDecision = time + 2
    }

    func startRest() {
        resting = true
        if pet.action != .falling && pet.action != .dragged { pet.action = .rest }
    }

    func endRest() {
        resting = false
        if pet.action == .rest { pet.action = .idle; nextDecision = time + 1 }
    }

    func setHidden(_ hidden: Bool) {
        if hidden { panel.orderOut(nil) } else { panel.orderFrontRegardless() }
    }

    // Called by InputView while you drag the pet around. No limits while dragging:
    // you can carry it anywhere, including onto another monitor.
    func beginDrag() { isDragging = true; targetX = nil; pet.action = .dragged }
    func dragTo(_ point: NSPoint) { position = point; panel.setFrameOrigin(point) }

    func endDrag() {
        isDragging = false
        vy = 0
        let screen = currentScreenFrame()
        position.x = min(max(position.x, screen.minX - Self.brainRect.minX), screen.maxX - Self.brainRect.maxX)
        position.y = min(max(position.y, screen.minY), screen.maxY - Self.size.height)
        if position.y - screen.minY < 50 {
            // Dropped near the bottom: land and go back to walking around.
            perchY = nil
            pet.action = .falling
        } else {
            // Dropped up high: stay exactly there.
            perchY = position.y
            pet.action = .idle
            nextDecision = time + 2
        }
        panel.setFrameOrigin(position)
    }

    /// Brings the pet back to the middle of the main screen (menu: "Bring Noggin back").
    func resetPosition() {
        perchY = nil
        targetX = nil
        let screen = Self.screenFrame(for: nil)
        position = NSPoint(x: screen.midX - Self.size.width / 2, y: screen.maxY - Self.size.height)
        vy = 0
        pet.action = .falling
        panel.setFrameOrigin(position)
        panel.orderFrontRegardless()
    }

    // MARK: - The heartbeat (60 times a second)

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(now - lastTick, 0.05)
        lastTick = now
        time += dt
        pet.phase = time

        if time > nextBlink { pet.blink = true; blinkUntil = time + 0.12; nextBlink = time + Double.random(in: 2.5...5.5) }
        if pet.blink && time > blinkUntil { pet.blink = false }

        // Which screen is the pet on right now? Re-checked every tick, so it follows you
        // across monitors, full-screen apps and resolution changes.
        let screen = currentScreenFrame()
        let ground = floorY(on: screen)

        switch pet.action {
        case .dragged, .rest:
            break
        case .falling:
            vy -= 2200 * dt                      // gravity
            position.y += vy * dt
            if position.y <= ground {
                position.y = ground
                if vy < -600 { vy = -vy * 0.3 }  // little bounce on a big drop
                else { vy = 0; pet.action = resting ? .rest : .idle; nextDecision = time + 1 }
            }
        case .walk:
            if let tx = targetX {
                let speed = 30 + 50 * pet.energy / 100   // tired brains walk slower
                let dir: Double = tx > position.x ? 1 : -1
                pet.facingRight = dir > 0
                position.x += dir * speed * dt
                if abs(tx - position.x) < 2 {
                    targetX = nil
                    pet.action = .idle
                    nextDecision = time + Double.random(in: 1.5...3.5)
                }
            } else {
                pet.action = .idle
            }
        case .react:
            if time > reactUntil { pet.action = .idle; nextDecision = time + 1 }
        case .sleep:
            let wakeUp = sleepUntil.isInfinite ? userIdle < 3 : time > sleepUntil
            if wakeUp { pet.action = .idle; nextDecision = time + 1.5 }
        case .idle, .sit:
            if time >= nextDecision { decide(screen: screen) }
        }

        // Keep the brain on its screen and standing on its floor (not while you're carrying it).
        if !isDragging {
            position.x = min(max(position.x, screen.minX - Self.brainRect.minX), screen.maxX - Self.brainRect.maxX)
            position.y = min(max(position.y, ground), screen.maxY - Self.size.height)
            if pet.action != .falling && position.y > ground + 0.5 { pet.action = .falling; vy = 0 }
        }
        if panel.frame.origin != position { panel.setFrameOrigin(position) }

        if pet.bubble != nil && time > bubbleUntil { pet.bubble = nil }

        // Clicks only land on the brain; anywhere else they pass straight through.
        let hit = NSRect(x: position.x + Self.brainRect.minX, y: position.y + Self.brainRect.minY,
                         width: Self.brainRect.width, height: Self.brainRect.height)
        let ignore = !(isDragging || hit.contains(NSEvent.mouseLocation))
        if panel.ignoresMouseEvents != ignore { panel.ignoresMouseEvents = ignore }
    }

    /// The dice roll: what to do next.
    private func decide(screen: NSRect) {
        let roll = Double.random(in: 0...1)
        if userIdle > 90 {                      // you walked away: it naps until you're back
            pet.action = .sleep
            sleepUntil = .infinity
            return
        }
        if pet.energy < 30 && roll < 0.35 {     // tired: short naps
            pet.action = .sleep
            sleepUntil = time + Double.random(in: 5...9)
            return
        }
        if perchY != nil {                      // placed up high: chill there, don't wander off
            pet.action = roll < 0.6 ? .idle : .sit
            nextDecision = time + Double.random(in: 3...7)
            return
        }
        if roll < 0.55 {
            let minX = screen.minX - Self.brainRect.minX
            let maxX = screen.maxX - Self.brainRect.maxX
            let distance = Double.random(in: 80...320) * (Bool.random() ? 1 : -1)
            targetX = min(max(position.x + distance, minX), maxX)
            pet.action = .walk
        } else if roll < 0.8 {
            pet.action = .idle
            nextDecision = time + Double.random(in: 2...5)
        } else {
            pet.action = .sit
            nextDecision = time + Double.random(in: 3...7)
        }
    }

    /// The usable area (minus menu bar and Dock) of the screen the pet is actually on,
    /// found from the pet's centre point rather than what the window last remembered.
    private func currentScreenFrame() -> NSRect {
        let center = NSPoint(x: position.x + Self.brainRect.midX, y: position.y + Self.brainRect.midY)
        let screens = NSScreen.screens
        if let match = screens.first(where: { $0.frame.contains(center) }) { return match.visibleFrame }
        // Off every screen (monitor unplugged, resolution changed): use the closest one.
        func distance(_ r: NSRect) -> CGFloat {
            hypot(max(r.minX - center.x, 0, center.x - r.maxX), max(r.minY - center.y, 0, center.y - r.maxY))
        }
        return screens.min(by: { distance($0.frame) < distance($1.frame) })?.visibleFrame ?? Self.screenFrame(for: nil)
    }

    /// Where the pet stands: the bottom of the screen, or the spot you placed it.
    private func floorY(on screen: NSRect) -> Double {
        guard let perch = perchY else { return screen.minY }
        return min(max(perch, screen.minY), screen.maxY - Self.size.height)
    }

    static func screenFrame(for window: NSWindow?) -> NSRect {
        (window?.screen ?? NSScreen.main ?? NSScreen.screens.first)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
    }
}

/// THE HANDS: turns your mouse into tap / double-tap / drag / right-click.
final class InputView: NSView {
    weak var owner: PetWindowController?
    private var downPoint = NSPoint.zero
    private var originAtDown = NSPoint.zero
    private var dragging = false
    private var pendingTap: DispatchWorkItem?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        downPoint = NSEvent.mouseLocation
        originAtDown = owner?.position ?? .zero
        dragging = false
    }

    override func mouseDragged(with event: NSEvent) {
        let p = NSEvent.mouseLocation
        let dx = p.x - downPoint.x, dy = p.y - downPoint.y
        if !dragging {
            guard hypot(dx, dy) >= 4 else { return }
            dragging = true
            pendingTap?.cancel()
            owner?.beginDrag()
        }
        owner?.dragTo(NSPoint(x: originAtDown.x + dx, y: originAtDown.y + dy))
    }

    override func mouseUp(with event: NSEvent) {
        if dragging {
            dragging = false
            owner?.endDrag()
            return
        }
        if event.clickCount >= 2 {
            pendingTap?.cancel()
            owner?.onDoubleTap?()
            return
        }
        // Wait a moment in case this turns into a double-tap.
        let work = DispatchWorkItem { [weak self] in self?.owner?.onTap?() }
        pendingTap = work
        DispatchQueue.main.asyncAfter(deadline: .now() + NSEvent.doubleClickInterval, execute: work)
    }

    override func rightMouseDown(with event: NSEvent) {
        guard let menu = owner?.menu else { return }
        NSMenu.popUpContextMenu(menu, with: event, for: self)
    }
}
