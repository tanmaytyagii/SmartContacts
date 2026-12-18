// Creates the README animation and static alternative with macOS AppKit/ImageIO.
// From the repository root, with .build/module-cache available:
// swift -module-cache-path .build/module-cache assets/readme/render-demo.swift
// The examples were checked against SmartContactsCore using isolated
// synthetic snapshots. This is an illustration of the engine, not app UI.

import AppKit
import ImageIO
import UniformTypeIdentifiers

struct Example {
    let query: String
    let result: String
    let evidence: String
    let ambiguous: Bool

    init(_ query: String, _ result: String, _ evidence: String, ambiguous: Bool = false) {
        self.query = query
        self.result = result
        self.evidence = evidence
        self.ambiguous = ambiguous
    }
}

let examples = [
    Example("Dharmendra", "Dharmender", "OSA · 2 edits"),
    Example("Shamra", "Sharma", "OSA · adjacent swap"),
    Example("Shiwam", "Shivam", "Phonetic key + OSA · 1 edit"),
    Example("Pooja", "Puja", "Phonetic key equivalence"),
    Example("धर्मेंद्र", "Dharmendra", "Devanagari → Latin"),
    Example("Rahul Sharma", "राहुल शर्मा", "Latin → Devanagari"),
    Example("Rahul", "Rahil  ·  Rakul", "OSA · two plausible spellings", ambiguous: true)
]

let ink = NSColor(srgbRed: 0.06, green: 0.11, blue: 0.17, alpha: 1)
let surface = NSColor(srgbRed: 0.10, green: 0.17, blue: 0.24, alpha: 1)
let outline = NSColor(srgbRed: 0.24, green: 0.34, blue: 0.42, alpha: 1)
let white = NSColor(srgbRed: 0.96, green: 0.98, blue: 0.99, alpha: 1)
let muted = NSColor(srgbRed: 0.73, green: 0.81, blue: 0.86, alpha: 1)
let mint = NSColor(srgbRed: 0.58, green: 0.91, blue: 0.77, alpha: 1)
let amber = NSColor(srgbRed: 0.98, green: 0.84, blue: 0.59, alpha: 1)

func rounded(_ rect: CGRect, radius: CGFloat, color: NSColor, border: NSColor? = nil) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    color.setFill()
    path.fill()
    if let border {
        border.setStroke()
        path.lineWidth = 1
        path.stroke()
    }
}

func text(_ value: String, x: CGFloat, y: CGFloat, size: CGFloat, color: NSColor, strong: Bool = false) {
    let isDevanagari = value.unicodeScalars.contains { (0x0900...0x097F).contains($0.value) }
    let family = isDevanagari ? (strong ? "DevanagariSangamMN-Bold" : "DevanagariSangamMN") :
        (strong ? "AvenirNext-DemiBold" : "AvenirNext-Medium")
    let font = NSFont(name: family, size: size) ?? NSFont.systemFont(ofSize: size, weight: strong ? .semibold : .medium)
    NSAttributedString(string: value, attributes: [.font: font, .foregroundColor: color])
        .draw(at: CGPoint(x: x, y: y))
}

func canvas(width: Int, height: Int, draw: () -> Void) -> CGImage {
    let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.translateBy(x: 0, y: CGFloat(height))
    context.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return context.makeImage()!
}

func frame(_ example: Example, index: Int, revealed: Bool) -> CGImage {
    canvas(width: 640, height: 326) {
        rounded(CGRect(x: 0, y: 0, width: 640, height: 326), radius: 0, color: ink)
        text("Conceptual engine demonstration", x: 30, y: 19, size: 20, color: white, strong: true)
        text("Synthetic snapshots", x: 30, y: 45, size: 15, color: muted)
        rounded(CGRect(x: 30, y: 77, width: 580, height: 80), radius: 13, color: surface, border: outline)
        text("QUERY", x: 47, y: 87, size: 13, color: muted, strong: true)
        text(example.query, x: 47, y: 105, size: 35, color: white, strong: true)

        let accent = example.ambiguous ? amber : mint
        rounded(CGRect(x: 30, y: 170, width: 580, height: 113), radius: 13, color: surface,
                border: revealed ? accent : outline)
        if revealed {
            text(example.ambiguous ? "ADDITIONAL MATCHES · NO PRIMARY" : "PRIMARY MATCH", x: 47, y: 182,
                 size: 14, color: accent, strong: true)
            text(example.result, x: 47, y: 202, size: 35, color: white, strong: true)
            text(example.evidence, x: 47, y: 249, size: 17, color: muted)
        } else {
            text("SEARCHENGINE", x: 47, y: 182, size: 14, color: muted, strong: true)
            text("Matching the query…", x: 47, y: 208, size: 27, color: muted, strong: true)
        }

        for offset in examples.indices {
            let x = CGFloat(30 + offset * 23)
            rounded(CGRect(x: x, y: 303, width: 18, height: 4), radius: 2, color: offset == index ? mint : outline)
        }
        text("Example \(index + 1) of \(examples.count)", x: 496, y: 294, size: 15, color: muted)
    }
}

let output = URL(fileURLWithPath: "assets/readme", isDirectory: true)
let gif = CGImageDestinationCreateWithURL(output.appendingPathComponent("search-demo.gif") as CFURL,
                                          UTType.gif.identifier as CFString, examples.count * 2, nil)!
CGImageDestinationSetProperties(gif, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for (index, example) in examples.enumerated() {
    for revealed in [false, true] {
        let image = frame(example, index: index, revealed: revealed)
        CGImageDestinationAddImage(gif, image,
            [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFDelayTime: revealed ? 2.3 : 0.65]] as CFDictionary)
    }
}
precondition(CGImageDestinationFinalize(gif), "Could not encode GIF")

let overview = canvas(width: 640, height: 584) {
    rounded(CGRect(x: 0, y: 0, width: 640, height: 584), radius: 0, color: ink)
    text("Search examples", x: 30, y: 20, size: 27, color: white, strong: true)
    text("Conceptual illustration · isolated synthetic snapshots", x: 30, y: 54, size: 17, color: muted)
    for (index, example) in examples.enumerated() {
        let y = CGFloat(88 + index * 68)
        rounded(CGRect(x: 30, y: y, width: 580, height: 60), radius: 9, color: surface, border: outline)
        text(example.query, x: 44, y: y + 5, size: 20, color: white, strong: true)
        text("→", x: 270, y: y + 5, size: 20, color: example.ambiguous ? amber : mint, strong: true)
        text(example.result, x: 304, y: y + 5, size: 20, color: white, strong: true)
        let detail = example.ambiguous ? "Additional · no primary · " + example.evidence : "Primary · " + example.evidence
        text(detail, x: 44, y: y + 32, size: 15, color: example.ambiguous ? amber : muted)
    }
}
let png = CGImageDestinationCreateWithURL(output.appendingPathComponent("search-examples.png") as CFURL,
                                          UTType.png.identifier as CFString, 1, nil)!
CGImageDestinationAddImage(png, overview, nil)
precondition(CGImageDestinationFinalize(png), "Could not encode PNG")
