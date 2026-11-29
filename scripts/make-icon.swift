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

func drawIcon(size: CGFloat) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: size / canvas, y: size / canvas)

    let body = CGRect(x: 100, y: 100, width: 824, height: 824)
    let shape = squircle(in: body)
    let space = CGColorSpaceCreateDeviceRGB()
    let navy = CGColor(red: 0.05, green: 0.10, blue: 0.28, alpha: 1)

    // Drop shadow under the body, like system icons.
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: CGColor(gray: 0, alpha: 0.28))
    ctx.addPath(shape)
    ctx.setFillColor(navy)
    ctx.fillPath()
    ctx.restoreGState()

    // Body: indigo at the top to deep navy at the bottom, with soft light from the top.
    ctx.saveGState()
    ctx.addPath(shape)
    ctx.clip()
    let background = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 0.27, green: 0.30, blue: 0.78, alpha: 1),
        CGColor(red: 0.13, green: 0.17, blue: 0.50, alpha: 1),
        navy,
    ] as CFArray, locations: [0, 0.55, 1])!
    ctx.drawLinearGradient(background, start: CGPoint(x: 512, y: 924), end: CGPoint(x: 512, y: 100), options: [])
    let gloss = CGGradient(colorsSpace: space, colors: [
        CGColor(gray: 1, alpha: 0.20), CGColor(gray: 1, alpha: 0),
    ] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(gloss, startCenter: CGPoint(x: 512, y: 980), startRadius: 0,
                           endCenter: CGPoint(x: 512, y: 980), endRadius: 640, options: [])

    // Three window columns at the bottom: the middle one lit, being pulled up by the magnet.
    let columnWidth: CGFloat = 196, gap: CGFloat = 24, columnHeight: CGFloat = 200
    let left = 512 - columnWidth * 1.5 - gap
    for index in 0..<3 {
        let lift: CGFloat = index == 1 ? 30 : 0
        let rect = CGRect(x: left + CGFloat(index) * (columnWidth + gap), y: 160 + lift, width: columnWidth, height: columnHeight)
        let path = CGPath(roundedRect: rect, cornerWidth: 26, cornerHeight: 26, transform: nil)
        ctx.saveGState()
        if index == 1 {
            ctx.setShadow(offset: CGSize(width: 0, height: -6), blur: 22, color: CGColor(red: 0.3, green: 0.85, blue: 1, alpha: 0.55))
            ctx.setFillColor(CGColor(red: 0.42, green: 0.86, blue: 1.0, alpha: 1))
        } else {
            ctx.setFillColor(CGColor(gray: 1, alpha: 0.20))
        }
        ctx.addPath(path)
        ctx.fillPath()
        ctx.restoreGState()
        // Title bar.
        let bar = CGRect(x: rect.minX, y: rect.maxY - 40, width: rect.width, height: 40)
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        ctx.setFillColor(index == 1 ? CGColor(gray: 1, alpha: 0.55) : CGColor(gray: 1, alpha: 0.14))
        ctx.fill(bar)
        ctx.restoreGState()
    }

    // The horseshoe magnet, opening down: a red arch with silver poles.
    let center = CGPoint(x: 512, y: 640)
    let radius: CGFloat = 178, thickness: CGFloat = 122, legBottom: CGFloat = 470
    let arch = CGMutablePath()
    arch.move(to: CGPoint(x: center.x - radius, y: legBottom))
    arch.addLine(to: CGPoint(x: center.x - radius, y: center.y))
    arch.addArc(center: center, radius: radius, startAngle: .pi, endAngle: 0, clockwise: true)
    arch.addLine(to: CGPoint(x: center.x + radius, y: legBottom))
    let magnet = arch.copy(strokingWithWidth: thickness, lineCap: .butt, lineJoin: .round, miterLimit: 10)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(red: 0.02, green: 0.03, blue: 0.15, alpha: 0.55))
    ctx.addPath(magnet)
    ctx.setFillColor(CGColor(red: 0.85, green: 0.13, blue: 0.20, alpha: 1))
    ctx.fillPath()
    ctx.restoreGState()

    ctx.saveGState()
    ctx.addPath(magnet)
    ctx.clip()
    let red = CGGradient(colorsSpace: space, colors: [
        CGColor(red: 1.0, green: 0.42, blue: 0.40, alpha: 1),
        CGColor(red: 0.90, green: 0.14, blue: 0.22, alpha: 1),
        CGColor(red: 0.62, green: 0.06, blue: 0.16, alpha: 1),
    ] as CFArray, locations: [0, 0.5, 1])!
    ctx.drawLinearGradient(red, start: CGPoint(x: 512, y: 880), end: CGPoint(x: 512, y: 470), options: [])
    // Silver poles at the ends of the legs.
    let poleHeight: CGFloat = 96
    let silver = CGGradient(colorsSpace: space, colors: [
        CGColor(gray: 0.98, alpha: 1), CGColor(gray: 0.78, alpha: 1), CGColor(gray: 0.62, alpha: 1),
    ] as CFArray, locations: [0, 0.55, 1])!
    for x in [center.x - radius, center.x + radius] {
        let pole = CGRect(x: x - thickness / 2, y: legBottom, width: thickness, height: poleHeight)
        ctx.saveGState()
        ctx.clip(to: pole)
        ctx.drawLinearGradient(silver, start: CGPoint(x: pole.minX, y: 0), end: CGPoint(x: pole.maxX, y: 0), options: [])
        ctx.restoreGState()
    }
    // A highlight along the arch.
    let shine = CGMutablePath()
    shine.addArc(center: center, radius: radius + thickness * 0.22, startAngle: .pi * 0.92, endAngle: .pi * 0.55, clockwise: true)
    ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.38))
    ctx.setLineWidth(18)
    ctx.setLineCap(.round)
    ctx.addPath(shine)
    ctx.strokePath()
    ctx.restoreGState()

    // Field lines between the poles and the lifted window.
    ctx.saveGState()
    ctx.setStrokeColor(CGColor(red: 0.55, green: 0.90, blue: 1, alpha: 0.75))
    ctx.setLineWidth(12)
    ctx.setLineCap(.round)
    for (index, width) in [CGFloat(52), 92].enumerated() {
        let y = 446 - CGFloat(index) * 24
        let line = CGMutablePath()
        line.move(to: CGPoint(x: 512 - width, y: y))
        line.addQuadCurve(to: CGPoint(x: 512 + width, y: y), control: CGPoint(x: 512, y: y - 22))
        ctx.addPath(line)
    }
    ctx.strokePath()
    ctx.restoreGState()

    ctx.restoreGState()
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
