#!/usr/bin/swift

/// generate-app-icon.swift — Generate Poda App Icon
/// Content centered with transparent padding so it matches system icon sizing.
/// Usage: swift generate-app-icon.swift

import AppKit

let canvasSize: CGFloat = 1024
let contentSize: CGFloat = 850      // visual content area (matches Settings icon ~83%)
let contentX = (canvasSize - contentSize) / 2
let contentY = (canvasSize - contentSize) / 2 + 10  // optical center

let outputPath = "Sources/Resources/icon.png"
let cornerRadius: CGFloat = 185

// ── 1. Create bitmap ────────────────────────────────────────────────
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(canvasSize),
    pixelsHigh: Int(canvasSize),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = ctx

let wholeRect = NSRect(origin: .zero, size: NSSize(width: canvasSize, height: canvasSize))
let contentRect = NSRect(x: contentX, y: contentY, width: contentSize, height: contentSize)

// ── 2. Clip to rounded rect ─────────────────────────────────────────
let clipPath = NSBezierPath(roundedRect: wholeRect, xRadius: cornerRadius, yRadius: cornerRadius)
clipPath.addClip()

// ── 3. Content background: warm white (only in content area) ────────
let bgPath = NSBezierPath(roundedRect: contentRect, xRadius: cornerRadius * (contentSize/canvasSize), yRadius: cornerRadius * (contentSize/canvasSize))
let bgGradient = NSGradient(
    colors: [
        NSColor(red: 0.95, green: 0.93, blue: 0.90, alpha: 1.0),
        NSColor(red: 0.91, green: 0.88, blue: 0.84, alpha: 1.0),
    ]
)
bgGradient?.draw(in: bgPath, angle: -45)

// ── 4. Tomato accent circle ─────────────────────────────────────────
let accentSize: CGFloat = 600
let accentRect = NSRect(
    x: contentX + (contentSize - accentSize) / 2,
    y: contentY + (contentSize - accentSize) / 2,
    width: accentSize,
    height: accentSize
)

NSColor.black.withAlphaComponent(0.08).setFill()
NSBezierPath(ovalIn: accentRect.offsetBy(dx: 0, dy: -3)).fill()

let accentGradient = NSGradient(
    colors: [
        NSColor(red: 0.92, green: 0.38, blue: 0.20, alpha: 1.0),
        NSColor(red: 0.80, green: 0.24, blue: 0.12, alpha: 1.0),
    ]
)
let accentPath = NSBezierPath(ovalIn: accentRect)
accentGradient?.draw(in: accentPath, angle: -45)

// ── 5. White badge ──────────────────────────────────────────────────
let badgeSize: CGFloat = 390
let badgeRect = NSRect(
    x: contentX + (contentSize - badgeSize) / 2,
    y: contentY + (contentSize - badgeSize) / 2,
    width: badgeSize,
    height: badgeSize
)

NSColor.black.withAlphaComponent(0.08).setFill()
NSBezierPath(ovalIn: badgeRect.offsetBy(dx: 0, dy: -3)).fill()

let badgeGradient = NSGradient(
    colors: [
        NSColor(white: 1.0, alpha: 1.0),
        NSColor(white: 0.94, alpha: 1.0),
    ]
)
let badgePath = NSBezierPath(ovalIn: badgeRect)
badgeGradient?.draw(in: badgePath, angle: 90)

// ── 6. Timer symbol ─────────────────────────────────────────────────
let symbolSize: CGFloat = 360
let symbolConfig = NSImage.SymbolConfiguration(pointSize: 340, weight: .medium)
guard let rawSymbol = NSImage(systemSymbolName: "timer", accessibilityDescription: "Poda") else {
    fputs("❌ Failed to load SF Symbol 'timer'\n", stderr)
    exit(1)
}
guard let symbolImage = rawSymbol.withSymbolConfiguration(symbolConfig) else {
    fputs("❌ Failed to configure symbol\n", stderr)
    exit(1)
}

let symbolRect = NSRect(
    x: contentX + (contentSize - symbolSize) / 2,
    y: contentY + (contentSize - symbolSize) / 2,
    width: symbolSize,
    height: symbolSize
)

let symbolCenterX = contentX + (contentSize - symbolSize) / 2 + symbolSize / 2

NSColor(red: 0.70, green: 0.28, blue: 0.12, alpha: 0.90).set()
symbolImage.draw(in: symbolRect, from: .zero, operation: .sourceOver, fraction: 1.0)

NSGraphicsContext.restoreGraphicsState()

// ── 8. Save as PNG ──────────────────────────────────────────────────
guard let pngData = rep.representation(using: .png, properties: [:]) else {
    fputs("❌ Failed to encode PNG\n", stderr)
    exit(1)
}

let outputURL = URL(fileURLWithPath: outputPath, relativeTo: URL(fileURLWithPath: FileManager.default.currentDirectoryPath))
try pngData.write(to: outputURL)
print("✅ App Icon generated: \(outputURL.path)")
