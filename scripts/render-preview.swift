#!/usr/bin/env swift

import CoreGraphics
import CoreText
import Foundation
import ImageIO
import UniformTypeIdentifiers

private struct Palette {
    static let page = color(0x07101F)
    static let terminal = color(0x0D1728)
    static let titleBar = color(0x172338)
    static let border = color(0x2A3953)
    static let text = color(0xDCE7F7)
    static let muted = color(0x8291AA)
    static let cyan = color(0x57D3E8)
    static let green = color(0x65D68A)
    static let yellow = color(0xF2C66D)
    static let purple = color(0xBE95FF)
    static let red = color(0xFF6B7A)

    private static func color(_ value: UInt32) -> CGColor {
        let red = CGFloat((value >> 16) & 0xFF) / 255
        let green = CGFloat((value >> 8) & 0xFF) / 255
        let blue = CGFloat(value & 0xFF) / 255
        return CGColor(red: red, green: green, blue: blue, alpha: 1)
    }
}

private struct TerminalLine {
    let appearsAt: Double
    let text: String
    let color: CGColor

    init(_ appearsAt: Double, _ text: String, _ color: CGColor = Palette.text) {
        self.appearsAt = appearsAt
        self.text = text
        self.color = color
    }
}

private let width = 1_200
private let height = 675
private let framesPerSecond = 12
private let duration = 12.0
private let command = "./workshop demo offline"

private let transcript: [TerminalLine] = [
    .init(1.35, ""),
    .init(1.45, "Offline rehearsal — SIMULATED, never presented as live output", Palette.yellow),
    .init(2.15, ""),
    .init(2.25, "1/4 — The local MCP contract", Palette.purple),
    .init(2.65, "→  One loopback endpoint; SAM handles the mesh.", Palette.cyan),
    .init(3.05, "   get_mesh_info              Inspect the mesh view", Palette.muted),
    .init(3.35, "   discover_remote_services   Find named capabilities", Palette.muted),
    .init(3.65, "   call_remote_tool           Invoke an authorized tool", Palette.muted),
    .init(4.15, ""),
    .init(4.25, "2/4 — Mesh visibility", Palette.purple),
    .init(4.65, "→  Ask the local node about peers and router connectivity.", Palette.cyan),
    .init(5.05, "   connected_peers=3   known_peers=7   router=true", Palette.green),
    .init(5.55, ""),
    .init(5.65, "3/4 — Capability discovery", Palette.purple),
    .init(6.05, "→  Looking for the ‘everything’ MCP service…", Palette.cyan),
    .init(6.55, "✓  Provider selected: 12D3KooWWo…7xQ9m2", Palette.green),
    .init(6.95, "   everything.echo       Echo text", Palette.muted),
    .init(7.25, "   everything.get-sum    Add two numbers", Palette.muted),
    .init(7.75, ""),
    .init(7.85, "4/4 — Policy-gated remote execution", Palette.purple),
    .init(8.30, "→  call everything.get-sum with 37.5 + 5.2", Palette.cyan),
    .init(9.00, "   The sum of 37.5 and 5.2 is 42.7.", Palette.text),
    .init(9.55, "✓  Remote result returned through the local MCP gateway.", Palette.green),
    .init(10.30, ""),
    .init(10.40, "Connectivity did not imply authorization.", Palette.yellow),
    .init(10.75, "Policy granted one named capability.", Palette.yellow),
]

private func roundedRect(
    _ context: CGContext,
    x: CGFloat,
    y: CGFloat,
    width: CGFloat,
    height: CGFloat,
    radius: CGFloat,
    color: CGColor
) {
    context.setFillColor(color)
    context.addPath(CGPath(
        roundedRect: CGRect(x: x, y: CGFloat(675) - y - height, width: width, height: height),
        cornerWidth: radius,
        cornerHeight: radius,
        transform: nil
    ))
    context.fillPath()
}

private func drawText(
    _ context: CGContext,
    _ text: String,
    x: CGFloat,
    y: CGFloat,
    font: CTFont,
    color: CGColor
) {
    let attributes = [
        kCTFontAttributeName: font,
        kCTForegroundColorAttributeName: color,
    ] as CFDictionary
    let attributed = CFAttributedStringCreate(nil, text as CFString, attributes)!
    let line = CTLineCreateWithAttributedString(attributed)
    context.textMatrix = .identity
    context.textPosition = CGPoint(x: x, y: CGFloat(height) - y - CTFontGetSize(font))
    CTLineDraw(line, context)
}

private func textWidth(_ text: String, font: CTFont) -> CGFloat {
    let attributes = [kCTFontAttributeName: font] as CFDictionary
    let attributed = CFAttributedStringCreate(nil, text as CFString, attributes)!
    let line = CTLineCreateWithAttributedString(attributed)
    return CGFloat(CTLineGetTypographicBounds(line, nil, nil, nil))
}

private func makeFrame(at time: Double) -> CGImage {
    let bytesPerRow = width * 4
    let storage = UnsafeMutablePointer<UInt8>.allocate(capacity: height * bytesPerRow)
    storage.initialize(repeating: 0, count: height * bytesPerRow)
    defer { storage.deallocate() }

    let context = CGContext(
        data: storage,
        width: width,
        height: height,
        bitsPerComponent: 8,
        bytesPerRow: bytesPerRow,
        space: CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    context.setAllowsAntialiasing(true)
    context.setShouldAntialias(true)

    context.setFillColor(Palette.page)
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))

    // Window shadow, terminal body, title bar, and subtle border.
    context.setShadow(offset: CGSize(width: 0, height: -14), blur: 30, color: CGColor(gray: 0, alpha: 0.45))
    roundedRect(context, x: 56, y: 44, width: 1_088, height: 587, radius: 18, color: Palette.terminal)
    context.setShadow(offset: .zero, blur: 0, color: nil)
    roundedRect(context, x: 56, y: 44, width: 1_088, height: 58, radius: 18, color: Palette.titleBar)
    context.setStrokeColor(Palette.border)
    context.setLineWidth(2)
    context.addPath(CGPath(
        roundedRect: CGRect(x: 56, y: 44, width: 1_088, height: 587),
        cornerWidth: 18,
        cornerHeight: 18,
        transform: nil
    ))
    context.strokePath()

    // macOS traffic lights.
    let lights: [(CGFloat, CGColor)] = [(0, Palette.red), (30, Palette.yellow), (60, Palette.green)]
    for (offset, color) in lights {
        context.setFillColor(color)
        context.fillEllipse(in: CGRect(x: 82 + offset, y: 603, width: 14, height: 14))
    }

    let titleFont = CTFontCreateWithName("SFMono-Semibold" as CFString, 16, nil)
    let bodyFont = CTFontCreateWithName("SFMono-Regular" as CFString, 21, nil)
    let smallFont = CTFontCreateWithName("SFMono-Semibold" as CFString, 13, nil)
    drawText(context, "sam-mesh-workshop — zsh", x: 435, y: 65, font: titleFont, color: Palette.muted)

    roundedRect(context, x: 920, y: 62, width: 184, height: 24, radius: 12, color: CGColor(red: 0.16, green: 0.12, blue: 0.04, alpha: 1))
    drawText(context, "OFFLINE REHEARSAL", x: 938, y: 66, font: smallFont, color: Palette.yellow)

    var visibleLines: [(String, CGColor)] = []
    let typedCount = min(command.count, max(0, Int(time / 1.15 * Double(command.count))))
    let typedCommand = String(command.prefix(typedCount))
    visibleLines.append(("❯  \(typedCommand)", time < 1.15 ? Palette.text : Palette.muted))
    for line in transcript where line.appearsAt <= time {
        visibleLines.append((line.text, line.color))
    }

    let maximumLines = 17
    if visibleLines.count > maximumLines {
        visibleLines = Array(visibleLines.suffix(maximumLines))
    }

    let left: CGFloat = 92
    let contentTop: CGFloat = 126
    let lineHeight: CGFloat = 28
    for (index, line) in visibleLines.enumerated() {
        let y = contentTop + CGFloat(index) * lineHeight
        drawText(context, line.0, x: left, y: y, font: bodyFont, color: line.1)
    }

    // Blinking cursor during command entry.
    if time < 1.25 && Int(time * 4).isMultiple(of: 2) {
        let commandWidth = textWidth("❯  \(typedCommand)", font: bodyFont)
        context.setFillColor(Palette.cyan)
        context.fill(CGRect(x: left + commandWidth + 3, y: 525, width: 12, height: 23))
    }

    // Playback progress line makes looping obvious without visual noise.
    roundedRect(context, x: 72, y: 617, width: 1_056, height: 3, radius: 1.5, color: Palette.border)
    roundedRect(context, x: 72, y: 617, width: 1_056 * CGFloat(time / duration), height: 3, radius: 1.5, color: Palette.cyan)

    return context.makeImage()!
}

private func render(to outputPath: String) throws {
    let outputURL = URL(fileURLWithPath: outputPath)
    try FileManager.default.createDirectory(
        at: outputURL.deletingLastPathComponent(),
        withIntermediateDirectories: true
    )

    let frameCount = Int(duration * Double(framesPerSecond))
    guard let destination = CGImageDestinationCreateWithURL(
        outputURL as CFURL,
        UTType.gif.identifier as CFString,
        frameCount,
        nil
    ) else {
        throw NSError(domain: "preview", code: 1, userInfo: [NSLocalizedDescriptionKey: "Could not create GIF destination"])
    }

    let fileProperties = [
        kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFLoopCount: 0,
        ],
    ] as CFDictionary
    CGImageDestinationSetProperties(destination, fileProperties)

    let frameProperties = [
        kCGImagePropertyGIFDictionary: [
            kCGImagePropertyGIFDelayTime: 1.0 / Double(framesPerSecond),
        ],
    ] as CFDictionary

    for frame in 0..<frameCount {
        autoreleasepool {
            let time = Double(frame) / Double(framesPerSecond)
            CGImageDestinationAddImage(destination, makeFrame(at: time), frameProperties)
        }
    }

    guard CGImageDestinationFinalize(destination) else {
        throw NSError(domain: "preview", code: 2, userInfo: [NSLocalizedDescriptionKey: "Could not finalize GIF"])
    }
}

let outputPath = CommandLine.arguments.dropFirst().first ?? "assets/workshop-preview.gif"
do {
    try render(to: outputPath)
    print("Rendered \(outputPath)")
} catch {
    fputs("Preview render failed: \(error.localizedDescription)\n", stderr)
    exit(1)
}
