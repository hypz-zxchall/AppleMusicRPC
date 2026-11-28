import AppKit
import Foundation

guard CommandLine.arguments.count >= 2 else {
    fputs("Usage: swift generate_icon.swift <output.icns>\n", stderr)
    exit(1)
}

let outputICNSPath = CommandLine.arguments[1]

func renderIcon(pixelSize: Int) -> Data? {
    let size = CGFloat(pixelSize)
    guard let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixelSize,
        pixelsHigh: pixelSize,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else { return nil }

    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

    let inset = size * 0.095
    let rect = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
    let cornerRadius = rect.width * 0.225
    let squircle = NSBezierPath(roundedRect: rect, xRadius: cornerRadius, yRadius: cornerRadius)

    // Drop shadow behind icon tile
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(calibratedWhite: 0, alpha: 0.30)
    shadow.shadowOffset = NSSize(width: 0, height: -size * 0.025)
    shadow.shadowBlurRadius = size * 0.045
    shadow.set()
    NSColor.black.setFill()
    squircle.fill()
    NSGraphicsContext.restoreGraphicsState()

    // Apple Music crimson-coral gradient fill
    NSGraphicsContext.saveGraphicsState()
    squircle.addClip()
    let gradient = NSGradient(colors: [
        NSColor(calibratedRed: 0.99, green: 0.36, blue: 0.44, alpha: 1.0),
        NSColor(calibratedRed: 0.98, green: 0.14, blue: 0.24, alpha: 1.0),
        NSColor(calibratedRed: 0.85, green: 0.06, blue: 0.22, alpha: 1.0)
    ])
    gradient?.draw(in: rect, angle: -65)

    // Soft top highlight sheen
    let sheenRect = NSRect(x: rect.minX, y: rect.midY, width: rect.width, height: rect.height * 0.5)
    let sheen = NSGradient(
        starting: NSColor.white.withAlphaComponent(0.24),
        ending: NSColor.white.withAlphaComponent(0.0)
    )
    sheen?.draw(in: sheenRect, angle: -90)
    NSGraphicsContext.restoreGraphicsState()

    // Subtle crisp inner border
    NSColor.white.withAlphaComponent(0.22).setStroke()
    squircle.lineWidth = max(1.0, size * 0.008)
    squircle.stroke()

    // Draw crisp SF Symbol note in the center
    if let noteSymbol = NSImage(systemSymbolName: "music.note", accessibilityDescription: nil) {
        let cfg = NSImage.SymbolConfiguration(pointSize: size * 0.42, weight: .bold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        let configured = noteSymbol.withSymbolConfiguration(cfg) ?? noteSymbol
        let symSize = configured.size
        let targetScale = (rect.width * 0.52) / max(symSize.width, symSize.height, 1)
        let drawW = symSize.width * targetScale
        let drawH = symSize.height * targetScale
        let drawRect = NSRect(
            x: rect.midX - drawW * 0.54,
            y: rect.midY - drawH * 0.48,
            width: drawW,
            height: drawH
        )
        configured.draw(in: drawRect)
    }

    // Small Discord-indigo status pill/badge in bottom right
    let badgeSize = rect.width * 0.29
    let badgeRect = NSRect(
        x: rect.maxX - badgeSize * 0.88,
        y: rect.minY - badgeSize * 0.08,
        width: badgeSize,
        height: badgeSize
    )
    let badgeOuter = NSBezierPath(ovalIn: badgeRect)
    NSColor.white.setFill()
    badgeOuter.fill()

    let innerInset = badgeSize * 0.12
    let badgeInnerRect = badgeRect.insetBy(dx: innerInset, dy: innerInset)
    let badgeInner = NSBezierPath(ovalIn: badgeInnerRect)
    NSColor(calibratedRed: 0.345, green: 0.396, blue: 0.949, alpha: 1.0).setFill()
    badgeInner.fill()

    if let waveSymbol = NSImage(systemSymbolName: "waveform", accessibilityDescription: nil) {
        let cfg = NSImage.SymbolConfiguration(pointSize: badgeInnerRect.width * 0.52, weight: .bold)
            .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
        let configured = waveSymbol.withSymbolConfiguration(cfg) ?? waveSymbol
        let symSize = configured.size
        let scale = (badgeInnerRect.width * 0.62) / max(symSize.width, symSize.height, 1)
        let drawW = symSize.width * scale
        let drawH = symSize.height * scale
        let drawRect = NSRect(
            x: badgeInnerRect.midX - drawW / 2,
            y: badgeInnerRect.midY - drawH / 2,
            width: drawW,
            height: drawH
        )
        configured.draw(in: drawRect)
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

let chunksSpec: [(tag: String, pixels: Int)] = [
    ("icp4", 16),
    ("ic11", 32),
    ("icp5", 32),
    ("ic12", 64),
    ("ic07", 128),
    ("ic13", 256),
    ("ic08", 256),
    ("ic14", 512),
    ("ic09", 512),
    ("ic10", 1024)
]

var bodyData = Data()
for spec in chunksSpec {
    guard let pngData = renderIcon(pixelSize: spec.pixels) else {
        fputs("Failed to render \(spec.tag) (\(spec.pixels)px)\n", stderr)
        exit(1)
    }
    guard let tagData = spec.tag.data(using: .ascii), tagData.count == 4 else {
        exit(1)
    }
    var chunkLength = UInt32(8 + pngData.count).bigEndian
    bodyData.append(tagData)
    withUnsafeBytes(of: &chunkLength) { bodyData.append(contentsOf: $0) }
    bodyData.append(pngData)
}

var icnsData = Data()
icnsData.append("icns".data(using: .ascii)!)
var totalLength = UInt32(8 + bodyData.count).bigEndian
withUnsafeBytes(of: &totalLength) { icnsData.append(contentsOf: $0) }
icnsData.append(bodyData)

let outputURL = URL(fileURLWithPath: outputICNSPath)
try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try icnsData.write(to: outputURL)

print("Generated AppIcon.icns (\(icnsData.count) bytes) at \(outputICNSPath)")
