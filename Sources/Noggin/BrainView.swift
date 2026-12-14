// THE BODY. Draws the brain with code (no image files):
// blobs for the shape, curves for the folds, and a face that changes with mood.
import SwiftUI

struct PetRootView: View {
    @ObservedObject var pet: PetModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            if let text = pet.bubble {
                BubbleView(text: text).padding(.bottom, 2)
            }
            BrainView(pet: pet)
        }
        .frame(width: PetWindowController.size.width, height: PetWindowController.size.height)
    }
}

struct BubbleView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12, weight: .medium, design: .rounded))
            .foregroundColor(Color(hex: 0x2A1A22))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.white)
                    .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
            )
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: 0x2A1A22, opacity: 0.12)))
            .frame(maxWidth: 220)
            .fixedSize(horizontal: false, vertical: true)
    }
}

struct BrainView: View {
    @ObservedObject var pet: PetModel

    var body: some View {
        let mood = pet.mood
        let walking = pet.action == .walk
        let airborne = pet.action == .falling || pet.action == .dragged
        let lowered = pet.action == .sit || mood == .sleeping
        let step = sin(pet.phase * 10)
        let bob = walking ? CGFloat(abs(step)) * 4 : CGFloat(sin(pet.phase * 2)) * 1.2
        let shake = pet.action == .react ? CGFloat(sin(pet.phase * 45)) * 1.8 : 0
        let squashY: CGFloat = lowered ? 0.88 : (walking ? 1 - CGFloat(abs(step)) * 0.04 : 1)
        let squashX: CGFloat = 2 - squashY

        ZStack(alignment: .bottom) {
            if !airborne && !lowered {
                HStack(spacing: 16) {
                    Capsule().fill(Palette.ink).frame(width: 14, height: 8)
                        .offset(y: walking ? -CGFloat(max(0, step)) * 4 : 0)
                    Capsule().fill(Palette.ink).frame(width: 14, height: 8)
                        .offset(y: walking ? -CGFloat(max(0, -step)) * 4 : 0)
                }
            }
            BrainCanvas(mood: mood, health: pet.health, energy: pet.energy, blink: pet.blink, focus: pet.inFocus)
                .frame(width: 84, height: 70)
                .scaleEffect(x: (pet.facingRight ? 1 : -1) * squashX, y: squashY, anchor: .bottom)
                .offset(x: shake, y: -(lowered ? 2 : 8) - bob)
            if mood == .sleeping {
                Text("z Z")
                    .font(.system(size: 11, weight: .heavy, design: .rounded))
                    .foregroundColor(Palette.ink.opacity(0.55))
                    .offset(x: 34, y: -76 - CGFloat((pet.phase * 6).truncatingRemainder(dividingBy: 8)))
            }
            if mood == .sick {
                Text("💧").font(.system(size: 11)).offset(x: 36, y: -58)
            }
        }
        .frame(width: 100, height: 100, alignment: .bottom)
        .rotationEffect(pet.action == .dragged ? .degrees(sin(pet.phase * 7) * 9) : .zero, anchor: .top)
    }
}

struct BrainCanvas: View {
    let mood: Mood
    let health: Double
    let energy: Double
    let blink: Bool
    let focus: Bool

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            let (fill, line) = colors
            let shape = Self.brainPath(w: w, h: h)
            ctx.stroke(shape, with: .color(line), lineWidth: 5)   // outline underneath...
            ctx.fill(shape, with: .color(fill))                   // ...fill on top hides inner overlaps
            ctx.stroke(Self.folds(w: w, h: h), with: .color(line.opacity(0.55)),
                       style: StrokeStyle(lineWidth: 2, lineCap: .round))
            if focus { Self.headband(ctx, w: w, h: h) }
            Self.face(ctx, w: w, h: h, mood: mood, blink: blink)
        }
    }

    private var colors: (Color, Color) {
        if health < 30 { return (Palette.sickFill, Palette.sickLine) }
        if energy < 30 { return (Palette.tiredFill, Palette.tiredLine) }
        if health >= 65 { return (Palette.pink, Palette.pinkLine) }
        return (Palette.paleFill, Palette.pinkLine)
    }

    /// Six overlapping blobs make a cloud-shaped brain.
    static func brainPath(w: CGFloat, h: CGFloat) -> Path {
        var p = Path()
        let blobs: [(CGFloat, CGFloat, CGFloat, CGFloat)] = [
            (0.30, 0.58, 0.28, 0.40), (0.70, 0.58, 0.28, 0.40),
            (0.24, 0.34, 0.20, 0.24), (0.50, 0.25, 0.25, 0.24), (0.76, 0.34, 0.20, 0.24),
            (0.50, 0.66, 0.42, 0.32),
        ]
        for (cx, cy, rx, ry) in blobs {
            p.addEllipse(in: CGRect(x: (cx - rx) * w, y: (cy - ry) * h, width: 2 * rx * w, height: 2 * ry * h))
        }
        return p
    }

    static func folds(w: CGFloat, h: CGFloat) -> Path {
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x * w, y: y * h) }
        var p = Path()
        p.move(to: pt(0.50, 0.08)); p.addQuadCurve(to: pt(0.48, 0.22), control: pt(0.56, 0.15))
        p.addQuadCurve(to: pt(0.50, 0.40), control: pt(0.41, 0.31))
        p.move(to: pt(0.14, 0.32)); p.addQuadCurve(to: pt(0.30, 0.24), control: pt(0.20, 0.20))
        p.move(to: pt(0.86, 0.32)); p.addQuadCurve(to: pt(0.70, 0.24), control: pt(0.80, 0.20))
        p.move(to: pt(0.08, 0.52)); p.addQuadCurve(to: pt(0.22, 0.44), control: pt(0.12, 0.40))
        p.move(to: pt(0.92, 0.52)); p.addQuadCurve(to: pt(0.78, 0.44), control: pt(0.88, 0.40))
        p.move(to: pt(0.30, 0.40)); p.addQuadCurve(to: pt(0.38, 0.31), control: pt(0.38, 0.40))
        p.move(to: pt(0.70, 0.40)); p.addQuadCurve(to: pt(0.62, 0.31), control: pt(0.62, 0.40))
        return p
    }

    /// Red sweatband during a focus session.
    static func headband(_ ctx: GraphicsContext, w: CGFloat, h: CGFloat) {
        let y = 0.36 * h
        ctx.fill(Path(roundedRect: CGRect(x: 0.06 * w, y: y, width: 0.88 * w, height: 7), cornerRadius: 3.5),
                 with: .color(Palette.band))
        var tails = Path()
        tails.move(to: CGPoint(x: 0.92 * w, y: y + 3.5)); tails.addLine(to: CGPoint(x: 1.02 * w, y: 0.28 * h))
        tails.move(to: CGPoint(x: 0.92 * w, y: y + 3.5)); tails.addLine(to: CGPoint(x: 1.03 * w, y: 0.47 * h))
        ctx.stroke(tails, with: .color(Palette.band), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }

    static func face(_ ctx: GraphicsContext, w: CGFloat, h: CGFloat, mood: Mood, blink: Bool) {
        let ink = Palette.ink
        let ey = 0.60 * h, my = 0.80 * h, mx = 0.5 * w
        let eyes = [0.37 * w, 0.63 * w]
        func stroke(_ p: Path, _ width: CGFloat = 2.2) {
            ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: width, lineCap: .round))
        }

        // Eyes
        for x in eyes {
            switch mood {
            case .happy, .okay:
                if blink {
                    var p = Path(); p.move(to: CGPoint(x: x - 4, y: ey)); p.addLine(to: CGPoint(x: x + 4, y: ey)); stroke(p)
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: ey - 5.2, width: 7.2, height: 10.4)), with: .color(ink))
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 1.6, y: ey - 3.8, width: 2.8, height: 2.8)), with: .color(.white))
                }
            case .tired:
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3.6, y: ey - 2, width: 7.2, height: 6)), with: .color(ink))
                var lid = Path(); lid.move(to: CGPoint(x: x - 5, y: ey - 2.5)); lid.addLine(to: CGPoint(x: x + 5, y: ey - 1.5))
                stroke(lid, 2.4)
            case .sick:
                var p = Path()
                p.move(to: CGPoint(x: x - 3.5, y: ey - 3.5)); p.addLine(to: CGPoint(x: x + 3.5, y: ey + 3.5))
                p.move(to: CGPoint(x: x - 3.5, y: ey + 3.5)); p.addLine(to: CGPoint(x: x + 3.5, y: ey - 3.5))
                stroke(p, 2)
            case .sleeping:
                var p = Path(); p.move(to: CGPoint(x: x - 4.5, y: ey))
                p.addQuadCurve(to: CGPoint(x: x + 4.5, y: ey), control: CGPoint(x: x, y: ey + 4.5)); stroke(p)
            case .shocked:
                let r = CGRect(x: x - 6, y: ey - 7, width: 12, height: 12)
                ctx.fill(Path(ellipseIn: r), with: .color(.white))
                ctx.stroke(Path(ellipseIn: r), with: .color(ink), lineWidth: 1.6)
                ctx.fill(Path(ellipseIn: CGRect(x: x - 2, y: ey - 2.5, width: 4, height: 4)), with: .color(ink))
            }
        }

        // Mouth (+ blush when happy)
        var m = Path()
        switch mood {
        case .happy:
            m.move(to: CGPoint(x: mx - 7, y: my - 1))
            m.addQuadCurve(to: CGPoint(x: mx + 7, y: my - 1), control: CGPoint(x: mx, y: my + 7)); stroke(m)
            for (i, x) in eyes.enumerated() {
                let cx = i == 0 ? x - 5 : x + 5
                ctx.fill(Path(ellipseIn: CGRect(x: cx - 4, y: ey + 5, width: 8, height: 4.5)), with: .color(Palette.blush))
            }
        case .okay:
            m.move(to: CGPoint(x: mx - 4.5, y: my - 1))
            m.addQuadCurve(to: CGPoint(x: mx + 4.5, y: my - 1), control: CGPoint(x: mx, y: my + 3.5)); stroke(m)
        case .tired:
            m.move(to: CGPoint(x: mx - 4.5, y: my)); m.addLine(to: CGPoint(x: mx + 4.5, y: my)); stroke(m)
        case .sick:
            m.move(to: CGPoint(x: mx - 7, y: my))
            m.addQuadCurve(to: CGPoint(x: mx - 2.3, y: my), control: CGPoint(x: mx - 4.6, y: my - 3))
            m.addQuadCurve(to: CGPoint(x: mx + 2.3, y: my), control: CGPoint(x: mx, y: my + 3))
            m.addQuadCurve(to: CGPoint(x: mx + 7, y: my), control: CGPoint(x: mx + 4.6, y: my - 3)); stroke(m, 2)
        case .shocked:
            ctx.stroke(Path(ellipseIn: CGRect(x: mx - 3.5, y: my - 3, width: 7, height: 8)), with: .color(ink), lineWidth: 2)
        case .sleeping:
            ctx.fill(Path(ellipseIn: CGRect(x: mx - 2, y: my - 1, width: 4, height: 3.5)), with: .color(ink))
        }
    }
}
