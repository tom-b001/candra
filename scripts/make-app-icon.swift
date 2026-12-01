// Draws Candra's app icon (the Radical Candor 2×2 as a target) at every macOS size into
// App/Assets.xcassets/AppIcon.appiconset. Run with `make icon`.
import AppKit
import CoreGraphics

let output = URL(fileURLWithPath: CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "App/Assets.xcassets/AppIcon.appiconset")

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha)
}

/// Apple's continuous-corner squircle, approximated by a superellipse.
func squircle(in rect: CGRect, exponent: CGFloat = 5) -> CGPath {
    let path = CGMutablePath()
    let a = rect.width / 2, b = rect.height / 2
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let c = cos(t), s = sin(t)
        let x = rect.midX + a * copysign(pow(abs(c), 2 / exponent), c)
        let y = rect.midY + b * copysign(pow(abs(s), 2 / exponent), s)
        if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
    }
    path.closeSubpath()
    return path
}

/// Draws the icon on a `pixels`-square canvas, laid out on Apple's 1024-point icon grid.
func render(pixels: Int) -> CGImage {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    let ctx = CGContext(
        data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let k = CGFloat(pixels) / 1024
    // Top-left origin, in 1024-grid units.
    ctx.translateBy(x: 0, y: CGFloat(pixels))
    ctx.scaleBy(x: k, y: -k)
    ctx.interpolationQuality = .high
    ctx.setShouldAntialias(true)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = squircle(in: body)
    let centre = CGPoint(x: body.midX, y: body.midY)
    /// A pixel at this size, in grid units, so small sizes keep crisp lines.
    let px = 1 / k

    // Drop shadow under the tile; shadows ignore the CTM, so they're in device pixels, y up.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12 * k), blur: 28 * k, color: color(0x000000, 0.30))
    ctx.addPath(shape)
    ctx.setFillColor(color(0xF3F4F6))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()

    // Crisp white, a touch greyer at the bottom.
    let paper = CGGradient(
        colorsSpace: space, colors: [color(0xFFFFFF), color(0xF3F4F6)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(
        paper, start: CGPoint(x: 512, y: body.minY), end: CGPoint(x: 512, y: body.maxY), options: [])

    // A soft red wash over the Radical Candor quadrant.
    let wash = CGGradient(
        colorsSpace: space,
        colors: [color(0xDC2626, 0.16), color(0xDC2626, 0.06), color(0xDC2626, 0)] as CFArray,
        locations: [0, 0.5, 1])!
    ctx.drawRadialGradient(
        wash, startCenter: CGPoint(x: 700, y: 320), startRadius: 0,
        endCenter: CGPoint(x: 700, y: 320), endRadius: 420, options: [])

    // The 2×2 axes, snapped to the pixel grid.
    let axisPixels = max(1, (10 * k).rounded())
    let axis = axisPixels / k
    let snapped = ((centre.x * k).rounded() + (Int(axisPixels) % 2 == 1 ? 0.5 : 0)) / k
    let reach: CGFloat = 300
    ctx.setStrokeColor(color(0xDC2626, 0.55))
    ctx.setLineWidth(axis)
    ctx.setLineCap(.round)
    ctx.move(to: CGPoint(x: snapped, y: centre.y - reach))
    ctx.addLine(to: CGPoint(x: snapped, y: centre.y + reach))
    ctx.move(to: CGPoint(x: centre.x - reach, y: snapped))
    ctx.addLine(to: CGPoint(x: centre.x + reach, y: snapped))
    ctx.strokePath()

    func dot(at point: CGPoint, radius: CGFloat, fill: CGColor, glow: CGColor? = nil, glowBlur: CGFloat = 0) {
        let r = max(radius, 1.2 * px)
        ctx.saveGState()
        if let glow { ctx.setShadow(offset: .zero, blur: glowBlur * k, color: glow) }
        ctx.setFillColor(fill)
        ctx.fillEllipse(in: CGRect(x: point.x - r, y: point.y - r, width: 2 * r, height: 2 * r))
        ctx.restoreGState()
    }

    // Muted neighbours: Ruinous Empathy (top left) and Obnoxious Aggression (bottom right).
    dot(at: CGPoint(x: 362, y: 372), radius: 40, fill: color(0xC8A27A, 0.60))
    dot(at: CGPoint(x: 668, y: 676), radius: 40, fill: color(0x9CA3AF, 0.60))

    // Radical Candor: a glowing red dot with a soft highlight.
    let candor = CGPoint(x: 668, y: 356)
    dot(at: candor, radius: 82, fill: color(0xDC2626), glow: color(0xEF4444, 0.55), glowBlur: 60)
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: candor.x - 82, y: candor.y - 82, width: 164, height: 164))
    ctx.clip()
    let shine = CGGradient(
        colorsSpace: space, colors: [color(0xF87171), color(0xDC2626), color(0xB91C1C)] as CFArray,
        locations: [0, 0.55, 1])!
    ctx.drawRadialGradient(
        shine, startCenter: CGPoint(x: candor.x - 26, y: candor.y - 30), startRadius: 0,
        endCenter: candor, endRadius: 82, options: [.drawsAfterEndLocation])
    ctx.restoreGState()

    ctx.restoreGState()

    // A faint dark rim so the white tile keeps its edge on light and dark Docks.
    ctx.addPath(shape)
    ctx.setStrokeColor(color(0x000000, 0.08))
    ctx.setLineWidth(max(3, px))
    ctx.strokePath()

    return ctx.makeImage()!
}

let sizes: [(points: Int, scale: Int)] = [16, 32, 128, 256, 512].flatMap { [($0, 1), ($0, 2)] }
var images: [String] = []
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
for (points, scale) in sizes {
    let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
    let rep = NSBitmapImageRep(cgImage: render(pixels: points * scale))
    try rep.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(name))
    images.append("""
        {
          "filename" : "\(name)",
          "idiom" : "mac",
          "scale" : "\(scale)x",
          "size" : "\(points)x\(points)"
        }
    """)
}
let contents = """
{
  "images" : [
\(images.joined(separator: ",\n"))
  ],
  "info" : {
    "author" : "xcode",
    "version" : 1
  }
}

"""
try contents.write(to: output.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
