// Draws ScrlFlip's app icon: writes AppIcon.icns next to this script, and a preview to docs/icon.png.
// Run: swift Icon/make-icon.swift            (build.sh does this when AppIcon.icns is missing)
//      swift Icon/make-icon.swift layers     the two layers for Icon Composer, in Icon/IconComposer/
//      swift Icon/make-icon.swift palettes   the other plate colours side by side, in Icon/palette-options.png
//
// Minimal, like the app: the menu bar's Trackpad icon (the SF Symbol rectangle.and.hand.point.up.left,
// outline, at semibold weight) in macOS's own frosted glass, on a blue plate like Weather's.
// The glass is white and nearly opaque at the top, clearer lower down where the blue tints it, with a
// fine light rim and a soft blue shadow. The plate is a blue gradient with a glass rim of its own
// (brightest top left and bottom right) and no shadow outside it, like current macOS icons.
// Follows the macOS icon grid: a 1024 canvas with an 824-point rounded-square body.
import AppKit
import CoreImage

let S: CGFloat = 1024
let N = Int(S)
let full = CGRect(x: 0, y: 0, width: S, height: S)
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
let gray = CGColorSpaceCreateDeviceGray()
let symbolName = "rectangle.and.hand.point.up.left"

func color(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
            blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
func linear(_ ctx: CGContext, _ colors: [CGColor], _ locations: [CGFloat], from: CGPoint, to: CGPoint) {
    let g = CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: locations)!
    ctx.drawLinearGradient(g, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}
func radial(_ ctx: CGContext, _ colors: [CGColor], _ locations: [CGFloat], center: CGPoint, radius: CGFloat,
            scaleY: CGFloat = 1) {
    let g = CGGradient(colorsSpace: rgb, colors: colors as CFArray, locations: locations)!
    ctx.saveGState()
    ctx.translateBy(x: center.x, y: center.y); ctx.scaleBy(x: 1, y: scaleY)
    ctx.drawRadialGradient(g, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: radius, options: [])
    ctx.restoreGState()
}

/// The macOS icon shape: straight sides with large, softly rounded corners.
func squircle(_ r: CGRect) -> CGPath {
    CGPath(roundedRect: r, cornerWidth: 222, cornerHeight: 222, transform: nil)
}

// MARK: Masks (white = inside), all in the canvas's own bottom-up coordinates.

func mask(_ draw: (CGContext) -> Void) -> CGImage {
    let ctx = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: gray,
                        bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    ctx.setFillColor(gray: 0, alpha: 1); ctx.fill(full)
    draw(ctx)
    return ctx.makeImage()!
}
func inverted(_ m: CGImage) -> CGImage {
    mask { ctx in
        ctx.setFillColor(gray: 1, alpha: 1); ctx.fill(full)
        ctx.setBlendMode(.difference); ctx.draw(m, in: full)
    }
}
/// One layer of the symbol (0 = hand, 1 = trackpad), drawn white into `rect`.
func symbolLayer(_ layer: Int, in rect: CGRect) -> CGImage {
    // Symbols draw reliably only in colour: draw white on clear, then lay that on the black mask.
    let colorCtx = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let colors: [NSColor] = layer == 0 ? [.white, .clear] : [.clear, .white]
    let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)!
        .withSymbolConfiguration(NSImage.SymbolConfiguration(paletteColors: colors))!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: colorCtx, flipped: false)
    image.draw(in: rect)
    NSGraphicsContext.restoreGraphicsState()
    let drawn = colorCtx.makeImage()!
    return mask { $0.draw(drawn, in: full) }
}
/// The bounding box of a mask's white pixels.
func bounds(_ m: CGImage) -> CGRect {
    let data = m.dataProvider!.data! as Data
    let row = m.bytesPerRow
    var minX = N, minY = N, maxX = -1, maxY = -1
    data.withUnsafeBytes { (p: UnsafeRawBufferPointer) in
        for y in 0..<N { for x in 0..<N where p[y * row + x] > 127 {
            minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
        } }
    }
    // Image rows run top-down; the canvas is bottom-up.
    return CGRect(x: minX, y: N - 1 - maxY, width: maxX - minX + 1, height: maxY - minY + 1)
}

// MARK: Glass effects, each confined to a mask.

/// The shape's shadow on whatever lies beneath, kept outside the shape so translucent glass stays clean.
func dropShadow(_ ctx: CGContext, _ m: CGImage, _ inv: CGImage, offset: CGFloat, blur: CGFloat, _ c: CGColor) {
    ctx.saveGState()
    ctx.clip(to: full, mask: inv)
    ctx.setShadow(offset: CGSize(width: 0, height: -offset), blur: blur, color: c)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.clip(to: full, mask: m); ctx.setFillColor(c); ctx.fill(full)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}
/// Light or shade falling inside the shape from its edge. Positive dy = from the top edge, downward;
/// positive dx = from the left edge, rightward.
func innerEdge(_ ctx: CGContext, _ m: CGImage, _ inv: CGImage, dx: CGFloat = 0, dy: CGFloat, blur: CGFloat, _ c: CGColor) {
    ctx.saveGState()
    ctx.clip(to: full, mask: m)
    ctx.setShadow(offset: CGSize(width: dx, height: -dy), blur: blur, color: c)
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    ctx.clip(to: full, mask: inv); ctx.setFillColor(c); ctx.fill(full)
    ctx.endTransparencyLayer()
    ctx.restoreGState()
}
func inside(_ ctx: CGContext, _ m: CGImage, _ draw: () -> Void) {
    ctx.saveGState(); ctx.clip(to: full, mask: m); draw(); ctx.restoreGState()
}
/// What is under the shape, blurred: frosted glass.
func frost(_ ctx: CGContext, _ m: CGImage, sigma: Double) {
    let behind = CIImage(cgImage: ctx.makeImage()!)
    let blurred = behind.clampedToExtent().applyingGaussianBlur(sigma: sigma).cropped(to: full)
    let image = CIContext().createCGImage(blurred, from: full)!
    inside(ctx, m) { ctx.draw(image, in: full) }
}


/// A mask's raw pixels (top-down rows), for measuring.
func pixels(_ m: CGImage) -> (bytes: [UInt8], row: Int) {
    let data = m.dataProvider!.data! as Data
    return ([UInt8](data), m.bytesPerRow)
}

/// The filled silhouette of an outline shape: everything the outside can't reach.
func silhouette(_ m: CGImage) -> CGImage {
    let (p, row) = pixels(m)
    var outside = [Bool](repeating: false, count: N * N)
    var stack = [0]
    outside[0] = true
    while let i = stack.popLast() {
        let x = i % N, y = i / N
        for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] {
            let nx = x + dx, ny = y + dy
            guard nx >= 0, ny >= 0, nx < N, ny < N else { continue }
            let j = ny * N + nx
            if !outside[j] && p[ny * row + nx] < 128 { outside[j] = true; stack.append(j) }
        }
    }
    var out = [UInt8](repeating: 0, count: N * N)
    for i in 0..<(N * N) where !outside[i] { out[i] = 255 }
    let provider = CGDataProvider(data: Data(out) as CFData)!
    return CGImage(width: N, height: N, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: N, space: gray,
                   bitmapInfo: CGBitmapInfo(rawValue: 0), provider: provider, decode: nil, shouldInterpolate: false,
                   intent: .defaultIntent)!
}

/// The symbol's trackpad, closed into a whole ring: same bounds and stroke width, and the corner
/// radius that best fits the symbol's own top-left corner.
/// The inner corner's radius, as a share of the outer one.
let innerCornerRatio: CGFloat = 0.62
func wholeTrackpad(_ m: CGImage) -> (ring: CGPath, width: CGFloat) {
    let box = bounds(m)
    let (p, row) = pixels(m)
    // Stroke width: across the left side, halfway down.
    let midRow = N - 1 - Int(box.midY)
    var w = 0
    while p[midRow * row + Int(box.minX) + w] > 127 { w += 1 }
    let width = CGFloat(w)
    // Corner: try radii and keep the one whose ring matches the symbol best in the top-left corner.
    let probe = 140
    var best = (r: CGFloat(0), miss: Int.max)
    for r in stride(from: width, through: 120, by: 1) {
        let ring = CGPath(roundedRect: box.insetBy(dx: width / 2, dy: width / 2), cornerWidth: r - width / 2,
                          cornerHeight: r - width / 2, transform: nil)
        let test = mask { $0.addPath(ring); $0.setLineWidth(width); $0.setStrokeColor(gray: 1, alpha: 1); $0.strokePath() }
        let (q, qrow) = pixels(test)
        var miss = 0
        let top = N - 1 - Int(box.maxY)
        for y in top..<(top + probe) { for x in Int(box.minX)..<(Int(box.minX) + probe) {
            if (p[y * row + x] > 127) != (q[y * qrow + x] > 127) { miss += 1 }
        } }
        if miss < best.miss { best = (r, miss) }
    }
    // Filled between two rounded rectangles rather than stroked: a stroke's inner corner is the outer
    // radius minus the stroke width, which at this weight is pinched and much tighter than the outside.
    // A rounder inner corner keeps the stroke's weight even round the bend.
    let inner = (best.r * innerCornerRatio).rounded()
    let ring = CGMutablePath()
    ring.addPath(CGPath(roundedRect: box, cornerWidth: best.r, cornerHeight: best.r, transform: nil))
    ring.addPath(CGPath(roundedRect: box.insetBy(dx: width, dy: width), cornerWidth: inner, cornerHeight: inner, transform: nil))
    print("trackpad ring: stroke \(width), corner radius \(best.r) outside, \(inner) inside")
    return (ring, width)
}

// MARK: The symbol

/// The symbol at semibold weight: strokes wide enough to read as glass, close to the App Store's weight.
/// Its two layers, the hand (first) and the trackpad (second), can be drawn on their own.
func symbol(_ colors: [NSColor]) -> NSImage {
    NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)!
        .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 100, weight: .semibold)
            .applying(NSImage.SymbolConfiguration(paletteColors: colors)))!
}
let symbolImage = symbol([.white, .white])
enum Part { case all, hand, trackpad }

/// The symbol, or one of its two layers, white.
func symbolMask(in rect: CGRect, _ part: Part = .all) -> CGImage {
    let colorCtx = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let image = switch part {
    case .all: symbolImage
    case .hand: symbol([.white, .clear])
    case .trackpad: symbol([.clear, .white])
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: colorCtx, flipped: false)
    image.draw(in: rect)
    NSGraphicsContext.restoreGraphicsState()
    let drawn = colorCtx.makeImage()!
    return mask { $0.draw(drawn, in: full) }
}

// MARK: Palettes

/// The plate's colours and the blue (or grey) the glass picks up from it.
struct Palette {
    let name: String
    let plate: [UInt32]        // top to bottom
    let stops: [CGFloat]
    let glass: [UInt32]        // the frosted white, top to bottom: tinted by the plate lower down
    let shadow: UInt32         // the glass's drop shadow
    let deepShadow: UInt32
    let tint: UInt32           // the coloured edge under the glass
    let cast: UInt32           // the hand's shadow on the trackpad
}
let palettes: [Palette] = [
    // The App Store's own blue: bright azure to a deeper blue.
    Palette(name: "Azure", plate: [0x008df2, 0x0081ef, 0x0a6fea, 0x1861e5], stops: [0, 0.35, 0.72, 1],
            glass: [0xffffff, 0xf7fbff, 0xe6f1fd, 0xd2e6fb], shadow: 0x0a3a9e, deepShadow: 0x08308a,
            tint: 0x1f7aea, cast: 0x1a4cb4),
    // SpotNotch's glowing pane: deep navy at the top lit to sky blue at the bottom.
    Palette(name: "Night Sky", plate: [0x0a1450, 0x16309a, 0x2f63e0, 0x5c9bf5, 0x8cc4ff], stops: [0, 0.24, 0.55, 0.82, 1],
            glass: [0xffffff, 0xf4f8ff, 0xe2edff, 0xd0e4ff], shadow: 0x050c3a, deepShadow: 0x050a30,
            tint: 0x2f63e0, cast: 0x0e2276),
    // Indigo to violet, away from the usual system blue.
    Palette(name: "Indigo", plate: [0x6f6cff, 0x5a55f2, 0x4a3fe0, 0x3b2bc8], stops: [0, 0.35, 0.72, 1],
            glass: [0xffffff, 0xf9f8ff, 0xebe9ff, 0xdcd8fd], shadow: 0x251a8c, deepShadow: 0x1d1478,
            tint: 0x5a4cf0, cast: 0x2e22a8),
    // Graphite, like Terminal or Activity Monitor: quiet, and the glass does the work.
    Palette(name: "Graphite", plate: [0x5d6168, 0x494c53, 0x36383e, 0x26272c], stops: [0, 0.35, 0.72, 1],
            glass: [0xffffff, 0xf8f9fa, 0xebedf0, 0xdcdfe4], shadow: 0x000000, deepShadow: 0x000000,
            tint: 0x6a7080, cast: 0x0c0d10),
]
/// The palette the app icon uses.
let chosen = palettes[1]

// MARK: Drawing

/// The two layers, as masks on the canvas: the hand in front, and the trackpad behind it, closed into
/// a whole ring that runs on under the hand (so the hand can cast its shadow onto it).
struct Layers { let hand: CGImage; let trackpad: CGImage; let box: CGRect }

/// `width` is the symbol's width; `optical` nudges it off the canvas's centre (bottom-up: negative y
/// is down). The sharp trackpad corner at the top left reads heavier than the hand's round bottom
/// right, so the box's centre isn't the visual centre.
func layers(width: CGFloat, optical: CGPoint) -> Layers {
    let image = symbolImage
    var place = CGRect(origin: .zero, size: CGSize(width: width, height: width * image.size.height / image.size.width))
    let trial = bounds(symbolMask(in: place))
    place.origin = CGPoint(x: (S / 2 - trial.midX + optical.x).rounded(), y: (S / 2 - trial.midY + optical.y).rounded())
    let box = bounds(symbolMask(in: place))
    let hand = symbolMask(in: place, .hand)
    let fitted = wholeTrackpad(symbolMask(in: place, .trackpad))
    let palm = silhouette(hand)
    let ringMask = mask { $0.addPath(fitted.ring); $0.setFillColor(gray: 1, alpha: 1); $0.fillPath(using: .evenOdd) }
    let trackpad = mask { ctx in
        ctx.draw(ringMask, in: full)
        ctx.setBlendMode(.multiply); ctx.draw(inverted(palm), in: full)   // tucked under the hand
    }
    return Layers(hand: hand, trackpad: trackpad, box: box)
}

// On the plate: about two thirds of it, like other apps' symbols.
let plateWidth: CGFloat = 630
let plateOptical = CGPoint(x: 21, y: -27)

func render(_ p: Palette, _ l: Layers) -> CGImage {
    let hand = l.hand, handInv = inverted(hand)
    let trackpad = l.trackpad, trackpadInv = inverted(trackpad)
    let box = l.box

    let ctx = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let plate = squircle(body)

    // 1. The plate's gradient, with a faint sheen at the top left.
    ctx.saveGState()
    ctx.addPath(plate); ctx.clip()
    linear(ctx, p.plate.map { color($0) }, p.stops, from: CGPoint(x: 0, y: body.maxY), to: CGPoint(x: 0, y: body.minY))
    radial(ctx, [color(0xffffff, 0.06), color(0xffffff, 0)], [0, 1],
           center: CGPoint(x: body.minX + 220, y: body.maxY - 150), radius: 560, scaleY: 0.75)
    ctx.restoreGState()
    // The plate's glass rim: a fine bright line just inside the edge, strongest top left and bottom right.
    ctx.saveGState()
    ctx.addPath(plate.copy(strokingWithWidth: 6, lineCap: .round, lineJoin: .round, miterLimit: 10)); ctx.clip()
    ctx.addPath(plate); ctx.clip()   // the inner half of the stroke only
    linear(ctx, [color(0xffffff, 0.75), color(0xffffff, 0.18), color(0xffffff, 0.05), color(0xffffff, 0.15),
                 color(0xffffff, 0.4)], [0, 0.25, 0.5, 0.75, 1],
           from: CGPoint(x: body.minX, y: body.maxY), to: CGPoint(x: body.maxX, y: body.minY))
    ctx.restoreGState()

    /// One layer of frosted glass: soft shadow, the blurred plate behind, white laid over it (nearly
    /// opaque at the top, clearer toward the bottom), and lit edges.
    func glass(_ m: CGImage, _ inv: CGImage) {
        dropShadow(ctx, m, inv, offset: 6, blur: 10, color(p.shadow, 0.38))
        dropShadow(ctx, m, inv, offset: 20, blur: 36, color(p.deepShadow, 0.34))
        frost(ctx, m, sigma: 12)
        inside(ctx, m) {
            linear(ctx, [color(p.glass[0], 0.96), color(p.glass[1], 0.93), color(p.glass[2], 0.89), color(p.glass[3], 0.85)],
                   [0, 0.35, 0.75, 1], from: CGPoint(x: 0, y: box.maxY), to: CGPoint(x: 0, y: box.minY))
        }
        // Thickness: the glass bends the plate's colour in along every edge, a soft tinted band just
        // inside the rim, so the edge reads as a rounded slab rather than a flat cut-out.
        innerEdge(ctx, m, inv, dy: 0, blur: 7, color(p.tint, 0.5))
        innerEdge(ctx, m, inv, dy: -3, blur: 6, color(p.tint, 0.22))     // a little more underneath
        // Specular: the light comes from the top left, so the edges facing it catch a crisp bright line
        // with a softer glow behind it; the opposite edges catch a fainter line where it passes through.
        innerEdge(ctx, m, inv, dx: 7, dy: 7, blur: 10, color(0xffffff, 0.75))
        innerEdge(ctx, m, inv, dx: 2.5, dy: 2.5, blur: 1.5, color(0xffffff, 1))
        innerEdge(ctx, m, inv, dx: -2, dy: -2, blur: 1.5, color(0xffffff, 0.8))
        innerEdge(ctx, m, inv, dy: 0, blur: 1, color(0xffffff, 0.55))    // fine rim all round
        // Reflection: a glossy sheen sweeping down from the top left, brightest at the top.
        inside(ctx, m) {
            linear(ctx, [color(0xffffff, 0.5), color(0xffffff, 0.12), color(0xffffff, 0)], [0, 0.4, 0.62],
                   from: CGPoint(x: box.minX, y: box.maxY), to: CGPoint(x: box.maxX, y: box.minY))
        }
    }

    // 2. The trackpad, the back layer.
    glass(trackpad, trackpadInv)
    // 3. Depth between the layers: the hand casts a shadow onto the trackpad beneath it,
    // like the layers of FaceTime's and Games' icons.
    ctx.saveGState()
    ctx.clip(to: full, mask: trackpad)
    ctx.clip(to: full, mask: handInv)
    // The hand widened a little, then blurred: dark right at the hand's edge and fading across the
    // trackpad, so the gap still reads at Dock and Launchpad sizes. Mostly straight round the hand (only
    // slightly down), since much of the trackpad it overlaps lies to its left.
    let spread = CIImage(cgImage: hand).applyingFilter("CIMorphologyMaximum", parameters: ["inputRadius": 6])
        .clampedToExtent().applyingGaussianBlur(sigma: 9)
        .transformed(by: CGAffineTransform(translationX: 0, y: -4)).cropped(to: full)
    let shade = mask { $0.draw(CIContext().createCGImage(spread, from: full)!, in: full) }
    ctx.clip(to: full, mask: shade)
    ctx.setFillColor(color(p.cast, 0.7)); ctx.fill(full)
    ctx.restoreGState()
    // 4. The hand, the front layer.
    glass(hand, handInv)
    return ctx.makeImage()!
}

func png(_ image: CGImage, size: Int) -> Data {
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!
}
/// A mask as a white shape on a clear background.
func whiteLayer(_ m: CGImage) -> CGImage {
    let ctx = CGContext(data: nil, width: N, height: N, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.clip(to: full, mask: m); ctx.setFillColor(color(0xffffff)); ctx.fill(full)
    return ctx.makeImage()!
}

// Files go next to this script (Icon/), whichever folder it's run from.
let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let docs = dir.deletingLastPathComponent().appendingPathComponent("docs")
let command = CommandLine.arguments.dropFirst().first ?? "icns"

switch command {
case "layers":
    // Layers for Icon Composer. Its canvas is the plate itself (1024, full bleed; it applies the
    // rounded shape), so the symbol is scaled up by 1024/824 to keep its size and offset on the plate.
    let k = S / body.width
    let l = layers(width: (plateWidth * k).rounded(),
                   optical: CGPoint(x: (plateOptical.x * k).rounded(), y: (plateOptical.y * k).rounded()))
    let out = dir.appendingPathComponent("IconComposer")
    try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)
    try png(whiteLayer(l.hand), size: N).write(to: out.appendingPathComponent("hand.png"))
    try png(whiteLayer(l.trackpad), size: N).write(to: out.appendingPathComponent("trackpad.png"))
    print("Wrote IconComposer/hand.png and IconComposer/trackpad.png")

case "palettes":
    // Every palette side by side, to choose from: palette-options.png.
    let l = layers(width: plateWidth, optical: plateOptical)
    let tile = 440, gap = 40, label = 70
    let w = palettes.count * tile + (palettes.count + 1) * gap, h = tile + label + gap
    let sheet = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    sheet.setFillColor(color(0xececec)); sheet.fill(CGRect(x: 0, y: 0, width: w, height: h))
    sheet.interpolationQuality = .high
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: sheet, flipped: false)
    for (i, p) in palettes.enumerated() {
        let x = gap + i * (tile + gap)
        sheet.draw(render(p, l), in: CGRect(x: x, y: label, width: tile, height: tile))
        let text = NSAttributedString(string: p.name, attributes: [
            .font: NSFont.systemFont(ofSize: 30, weight: .medium), .foregroundColor: NSColor(white: 0.2, alpha: 1)])
        text.draw(at: NSPoint(x: CGFloat(x) + (CGFloat(tile) - text.size().width) / 2, y: 22))
    }
    NSGraphicsContext.restoreGraphicsState()
    let data = NSBitmapImageRep(cgImage: sheet.makeImage()!).representation(using: .png, properties: [:])!
    try data.write(to: dir.appendingPathComponent("palette-options.png"))
    print("Wrote palette-options.png")

default:
    let master = render(chosen, layers(width: plateWidth, optical: plateOptical))
    let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("AppIcon.iconset")
    try? FileManager.default.removeItem(at: iconset)
    try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
    for base in [16, 32, 128, 256, 512] {
        try png(master, size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
        try png(master, size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
    }
    try FileManager.default.createDirectory(at: docs, withIntermediateDirectories: true)
    try png(master, size: 1024).write(to: docs.appendingPathComponent("icon.png"))
    let task = Process()
    task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    task.arguments = ["-c", "icns", iconset.path, "-o", dir.appendingPathComponent("AppIcon.icns").path]
    try task.run()
    task.waitUntilExit()
    print(task.terminationStatus == 0 ? "Wrote AppIcon.icns" : "iconutil failed")
}
