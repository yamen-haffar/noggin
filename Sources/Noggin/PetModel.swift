// What the pet IS right now. The brain (PetWindowController) changes these,
// and the drawing (BrainView) redraws itself whenever they change.
import SwiftUI

enum PetAction {
    case idle, walk, sit, sleep, dragged, falling, react, rest
}

enum Mood {
    case happy, okay, tired, sick, sleeping, shocked
}

@MainActor
final class PetModel: ObservableObject {
    @Published var action: PetAction = .falling
    @Published var facingRight = true
    @Published var phase: Double = 0        // animation clock, in seconds
    @Published var blink = false
    @Published var bubble: String?
    @Published var health: Double = 70
    @Published var energy: Double = 100
    @Published var inFocus = false

    /// The face it pulls. Actions win first, then health, then energy.
    var mood: Mood {
        switch action {
        case .react: return .shocked
        case .sleep, .rest: return .sleeping
        default: break
        }
        if health < 30 { return .sick }
        if energy < 30 { return .tired }
        if health >= 65 { return .happy }
        return .okay
    }
}
