# Noggin 🧠

A little brain that lives on your Mac's screen and reacts to how you spend your time.
Real work keeps it healthy. Netflix and doomscrolling make it sick. Long sessions make it tired.

Native macOS app written in **Swift** (AppKit + SwiftUI). No dependencies. All tracking stays on your Mac.

## What it does

| Feature | How it feels |
|---|---|
| **Brain health** | Work apps and sites (Xcode, Google Docs, GitHub…) heal it. Time-wasters (Netflix, YouTube, TikTok…) drain it twice as fast. Below 30% it turns green and sick. |
| **Energy** | Drains while you're at the screen, refills when you step away. Low energy = droopy eyes, slow walking, naps. |
| **Caught you** | Switch to a time-waster and it turns to stare at you: "really? youtube.com? 😐" |
| **Focus & breaks** | 25-minute focus sessions (it wears a headband; wasting time during focus hurts double, finishing gives +10 health) and 5-minute breaks (it naps with you). |
| **Daily report** | Double-tap for health/energy bars, today's work vs wasted time, and the last 7 days. |

**Touch it:** tap = reaction + status line · double-tap = stats panel · drag = pick it up and drop it (it falls) · right-click = menu.

## How it works

The app is five small parts that each do one job:

```
                 ┌──────────────────────────┐
   every 3 sec   │ ActivityTracker (eyes)   │  which app / website is in front?
  ┌──────────────│ work · waste · idle      │
  │              └──────────────────────────┘
  ▼
┌──────────────────────┐   health, energy   ┌──────────────────────────────┐
│ AppDelegate          │ ─────────────────► │ PetWindowController          │
│ (conductor)          │                    │  glass: see-through window   │
│ sessions, menus,     │ ◄───────────────── │  clock: 60 ticks / second    │
│ "caught you"         │   taps, drags      │  brain: dice-roll decisions  │
└──────────────────────┘                    └──────────────┬───────────────┘
  │                                                        │ updates
  ▼                                                        ▼
┌──────────────────────┐                    ┌──────────────────────────────┐
│ StatsStore (notebook)│                    │ PetModel → BrainView (body)  │
│ state.json on disk   │                    │ brain drawn in code, 6 moods │
└──────────────────────┘                    └──────────────────────────────┘
```

- **The glass** (`PetWindowController.swift`): a borderless, transparent window that floats above every app on every desktop. It only catches the mouse when the cursor is over the brain; everywhere else, clicks pass straight through to your apps.
- **The clock**: a timer ticks 60 times a second. Each tick applies gravity, moves the brain a little, and redraws it.
- **The brain**: a small state machine (idle, walk, sit, sleep, dragged, falling, react, rest). Every few seconds it rolls dice to pick what to do next, weighted by energy and whether you're at the computer.
- **The eyes** (`ActivityTracker.swift`): asks macOS for the frontmost app; for browsers it asks for the current tab's URL through AppleScript. Then it matches against your lists.
- **The notebook** (`StatsStore.swift`): health, energy and daily totals, saved as JSON. Time away from the Mac counts as rest.
- **The body** (`BrainView.swift`): the brain is drawn with SwiftUI `Canvas` paths (six overlapping blobs, fold curves, a face per mood). There are no image files.

## Build & run

Requires macOS 14+ and Xcode or the Command Line Tools.

```bash
./build_app.sh        # builds build/Noggin.app
open build/Noggin.app
```

The first time you visit a website, macOS asks whether Noggin may control your browser. That's how it reads the current URL. Say OK.

Your work and waste lists live in `~/Library/Application Support/Noggin/lists.json`. Edit them from the 🧠 menu, then choose **Reload lists**.

## Privacy

Nothing is uploaded. The app stores only per-day totals (seconds of work, waste and neutral) plus the current health and energy.

## Files

| File | Role |
|---|---|
| `main.swift` | Starts the app with no Dock icon |
| `AppDelegate.swift` | Wires everything together; menus, sessions, reactions |
| `PetWindowController.swift` | Window, 60 fps loop, physics, decisions, mouse input |
| `PetModel.swift` | The pet's current state and mood |
| `BrainView.swift` | Drawing: brain, face, feet, speech bubble |
| `ActivityTracker.swift` | Frontmost app + browser URL → work / waste / neutral / idle |
| `StatsStore.swift` | Health, energy, daily records, saving to disk |
| `PanelView.swift` | Double-tap stats panel and weekly report |

## Roadmap

- Walk on top of open windows and fall when one moves
- Custom characters
- Talk to it (AI chat)
- Signed + notarized download
