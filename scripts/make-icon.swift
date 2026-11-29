// Draws the app icon and writes Resources/AppIcon.icns.
// Run from the repo root: swift scripts/make-icon.swift
import AppKit

let canvas: CGFloat = 1024
let outputDir = URL(fileURLWithPath: "Resources")
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")

/// macOS icon body: 824 pt rounded square centered on a 1024 canvas, with continuous (squircle) corners.
func squircle(in rect: CGRect) -> CGPath {
    let path = CGMutablePath()
    let n: CGFloat = 5 // superellipse exponent: close to Apple's continuous corners
    let a = rect.width / 2, b = rect.height / 2
    let center = CGPoint(x: rect.midX, y: rect.midY)
    let steps = 720
    for i in 0...steps {
        let t = CGFloat(i) / CGFloat(steps) * 2 * .pi
        let cosT = cos(t), sinT = sin(t)
        let x = center.x + a * (cosT >= 0 ? 1 : -1) * pow(abs(cosT), 2 / n)
        let y = center.y + b * (sinT >= 0 ? 1 : -1) * pow(abs(sinT), 2 / n)
        i == 0 ? path.move(to: CGPoint(x: x, y: y)) : path.addLine(to: CGPoint(x: x, y: y))
    }
    path.closeSubpath()
    return path
}

let space = CGColorSpaceCreateDeviceRGB()

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor { CGColor(red: r, green: g, blue: b, alpha: a) }

func body(_ ctx: CGContext, _ colors: [CGColor]) {
    let shape = squircle(in: CGRect(x: 100, y: 100, width: 824, height: 824))
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.28))
    ctx.addPath(shape); ctx.setFillColor(colors.last!); ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(shape); ctx.clip()
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 300, y: 924), end: CGPoint(x: 724, y: 100),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
    let gloss = CGGradient(colorsSpace: space, colors: [CGColor(gray: 1, alpha: 0.18), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(gloss, startCenter: CGPoint(x: 512, y: 980), startRadius: 0, endCenter: CGPoint(x: 512, y: 980), endRadius: 640, options: [])
    ctx.restoreGState()
}

func rounded(_ ctx: CGContext, _ rect: CGRect, _ r: CGFloat, fill: CGColor? = nil, stroke: CGColor? = nil, width: CGFloat = 0) {
    let path = CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)
    if let fill { ctx.addPath(path); ctx.setFillColor(fill); ctx.fillPath() }
    if let stroke { ctx.addPath(path); ctx.setStrokeColor(stroke); ctx.setLineWidth(width); ctx.strokePath() }
}

func glowFill(_ ctx: CGContext, _ rect: CGRect, _ r: CGFloat, _ top: CGColor, _ bottom: CGColor, glow: CGColor) {
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 40, color: glow)
    rounded(ctx, rect, r, fill: bottom)
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(CGPath(roundedRect: rect, cornerWidth: r, cornerHeight: r, transform: nil)); ctx.clip()
    let g = CGGradient(colorsSpace: space, colors: [top, bottom] as CFArray, locations: nil)!
    ctx.drawLinearGradient(g, start: CGPoint(x: rect.midX, y: rect.maxY), end: CGPoint(x: rect.midX, y: rect.minY), options: [])
    ctx.restoreGState()
}

/// Corner brackets around a rectangle: snap guides.
func brackets(_ ctx: CGContext, _ rect: CGRect, length: CGFloat, width: CGFloat, color c: CGColor) {
    ctx.setStrokeColor(c); ctx.setLineWidth(width); ctx.setLineCap(.round); ctx.setLineJoin(.round)
    for (x, dx) in [(rect.minX, 1.0), (rect.maxX, -1.0)] {
        for (y, dy) in [(rect.minY, 1.0), (rect.maxY, -1.0)] {
            ctx.move(to: CGPoint(x: x, y: y + dy * length)); ctx.addLine(to: CGPoint(x: x, y: y)); ctx.addLine(to: CGPoint(x: x + dx * length, y: y))
        }
    }
    ctx.strokePath()
}

/// A wide screen with three columns; the middle one lit, with snap brackets around it.
func drawArtwork(_ ctx: CGContext) {
    body(ctx, [color(0.30, 0.28, 0.85), color(0.16, 0.13, 0.48), color(0.07, 0.06, 0.22)])
    let screen = CGRect(x: 190, y: 300, width: 644, height: 400)
    rounded(ctx, screen, 40, fill: CGColor(gray: 0, alpha: 0.22), stroke: CGColor(gray: 1, alpha: 0.35), width: 10)
    let inner = screen.insetBy(dx: 30, dy: 30)
    let gap: CGFloat = 22
    let side = (inner.width - 2 * gap) * 0.27
    let middle = inner.width - 2 * gap - 2 * side
    rounded(ctx, CGRect(x: inner.minX, y: inner.minY, width: side, height: inner.height), 18, fill: CGColor(gray: 1, alpha: 0.18))
    rounded(ctx, CGRect(x: inner.maxX - side, y: inner.minY, width: side, height: inner.height), 18, fill: CGColor(gray: 1, alpha: 0.18))
    let lit = CGRect(x: inner.minX + side + gap, y: inner.minY, width: middle, height: inner.height)
    glowFill(ctx, lit, 18, color(0.55, 0.95, 1), color(0.25, 0.65, 1), glow: color(0.4, 0.85, 1, 0.8))
    brackets(ctx, lit.insetBy(dx: -26, dy: -26), length: 60, width: 18, color: CGColor(gray: 1, alpha: 0.95))
}


func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: size / canvas, y: size / canvas)
    drawArtwork(ctx)
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = CGFloat(points * scale)
        let name = scale == 1 ? "icon_\(points)x\(points).png" : "icon_\(points)x\(points)@2x.png"
        let data = drawIcon(size: pixels).representation(using: .png, properties: [:])!
        try data.write(to: iconset.appendingPathComponent(name))
    }
}
try drawIcon(size: 1024).representation(using: .png, properties: [:])!
    .write(to: outputDir.appendingPathComponent("AppIcon-1024.png"))

let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", iconset.path, "-o", outputDir.appendingPathComponent("AppIcon.icns").path]
try iconutil.run()
iconutil.waitUntilExit()
print(iconutil.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
