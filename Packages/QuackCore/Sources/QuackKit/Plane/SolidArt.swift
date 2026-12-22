import CoreGraphics
import QuackCore
import SpriteKit

/// A model's drawing put on a bitmap: each part's outline in ink underneath,
/// its faces over that in shade, the lit ones over those, then its seams and
/// decals. The colours come from whoever knows what the paints mean.
enum SolidArt {
    static let ink = RGB(0x1F1F1F)
    /// What shade leans toward: a dusky violet, warm enough not to grey the cream.
    static let shadow = RGB(0x2B2146)

    /// Bitmap pixels per scene point; the scene sets it from its view.
    static var pixelScale: CGFloat = 2

    /// A model as a sprite, `pointsPerUnit` scene points to the model's unit.
    static func sprite(
        _ model: Model, pose: Pose, reach: Double, pointsPerUnit: CGFloat, colours: Colours
    ) -> SKSpriteNode {
        let side = 2 * CGFloat(reach) * pointsPerUnit
        let sprite = SKSpriteNode()
        sprite.size = CGSize(width: side, height: side)
        let image = image(
            model.drawing(pose), reach: reach, unit: pointsPerUnit * pixelScale, colours: colours)
        if let image { sprite.texture = SKTexture(cgImage: image) }
        return sprite
    }

    /// The colour of a paint in the light and out of it.
    struct Colours {
        var of: (Paint) -> (RGB, alpha: Double)
        var shade = 0.24

        func fill(_ paint: Paint, lit: Bool) -> CGColor {
            let (c, alpha) = of(paint)
            let rgb = lit ? c : c.mix(SolidArt.shadow, shade)
            return CGColor(red: rgb.r, green: rgb.g, blue: rgb.b, alpha: alpha)
        }
    }

    /// The paints that are the same on every model; the rest are ink until
    /// a livery or a palette says otherwise.
    private static let paints: [Paint: (RGB, alpha: Double)] = [
        .duck: (RGB(0xF2B705), 1), .beak: (RGB(0xE8702A), 1), .helmet: (RGB(0x5C3A1C), 1),
        .goggle: (RGB(0x8CB8E6), 1), .gunMetal: (RGB(0x4A4F57), 1), .wood: (RGB(0x9A6A3A), 1),
        .glass: (RGB(0xEAF4FF), 1), .shine: (.white, 0.5), .sandbag: (RGB(0xB8A77A), 1),
        .steel: (RGB(0x3A3F47), 1),
    ]

    static func common(_ paint: Paint) -> (RGB, alpha: Double) {
        paints[paint] ?? (ink, 1)
    }

    /// Draw into a context whose origin is the model's and whose unit is the model's.
    static func draw(_ drawing: Drawing, in ctx: CGContext, colours: Colours) {
        ctx.setLineJoin(.round)
        ctx.setLineCap(.round)
        for part in drawing.parts { draw(part, in: ctx, colours: colours) }
    }

    private static func path(_ faces: [Drawing.Face]) -> CGPath {
        let p = CGMutablePath()
        for f in faces {
            p.addLines(between: f.points.map { CGPoint(x: $0.x, y: $0.y) })
            p.closeSubpath()
        }
        return p
    }

    private static func stroke(
        _ lines: [Drawing.Line], width: Double, colour: CGColor, in ctx: CGContext
    ) {
        guard !lines.isEmpty, width > 0 else { return }
        for l in lines {
            ctx.move(to: CGPoint(x: l.a.x, y: l.a.y))
            ctx.addLine(to: CGPoint(x: l.b.x, y: l.b.y))
        }
        ctx.setStrokeColor(colour)
        ctx.setLineWidth(width)
        ctx.strokePath()
    }

    private static func draw(_ part: Drawing.Part, in ctx: CGContext, colours: Colours) {
        let inkColour = colours.fill(.ink, lit: true)
        let clear = part.alpha < 1
        // Opaque: the ink goes under the fills and shows outside them. See-through: over.
        if !clear { stroke(part.outline, width: part.ink * 2, colour: inkColour, in: ctx) }
        ctx.setAlpha(part.alpha)
        var paints: [Paint] = []
        for f in part.faces where !paints.contains(f.paint) { paints.append(f.paint) }
        for paint in paints {
            let mine = part.faces.filter { $0.paint == paint }
            let lit = mine.filter(\.lit)
            if clear || lit.count < mine.count {
                ctx.addPath(path(clear ? mine.filter { !$0.lit } : mine))
                ctx.setFillColor(colours.fill(paint, lit: false))
                ctx.fillPath()
            }
            ctx.addPath(path(lit))
            ctx.setFillColor(colours.fill(paint, lit: true))
            ctx.fillPath()
        }
        ctx.setAlpha(1)
        if clear { stroke(part.outline, width: part.ink, colour: inkColour, in: ctx) }
        stroke(part.seams, width: max(0.8, part.ink * 0.8), colour: inkColour, in: ctx)
        for d in part.decals {
            ctx.addPath(path([d]))
            ctx.setFillColor(colours.fill(d.paint, lit: d.lit))
            ctx.fillPath()
        }
    }

    /// A model drawn on a square bitmap `reach` model units from its middle
    /// to each edge, at `unit` pixels a model unit.
    static func image(_ drawing: Drawing, reach: Double, unit: CGFloat, colours: Colours)
        -> CGImage?
    {
        let side = max(1, Int((2 * CGFloat(reach) * unit).rounded(.up)))
        guard
            let ctx = CGContext(
                data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        ctx.translateBy(x: CGFloat(side) / 2, y: CGFloat(side) / 2)
        ctx.scaleBy(x: unit, y: unit)
        draw(drawing, in: ctx, colours: colours)
        return ctx.makeImage()
    }
}

extension RGB {
    init(_ c: Livery.Color) {
        self.init(r: c.red, g: c.green, b: c.blue)
    }
}

extension Livery {
    /// The plane's paints in this livery's colours.
    var colours: SolidArt.Colours {
        SolidArt.Colours(of: { paint in
            switch paint {
            case .body: return (RGB(body), 1)
            case .wing: return (RGB(wing), 1)
            case .trim: return (RGB(trim), 1)
            case .emblemInk: return (RGB(emblemInk), 1)
            case .emblemField: return (RGB(emblemField), 1)
            default: return SolidArt.common(paint)
            }
        })
    }
}
