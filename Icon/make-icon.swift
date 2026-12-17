// Draws ScrlFlip's app icon: writes AppIcon.icns next to this script, and a preview to docs/icon.png.
// Run: swift Icon/make-icon.swift                    the light icon (build.sh does this when AppIcon.icns is missing)
//      APPEARANCE=dark swift Icon/make-icon.swift    the dark icon, AppIcon-Dark.icns and docs/icon-dark.png
//      SWITCH_ONLY=1 swift Icon/make-icon.swift      just the switch on a transparent background, no tile
//                                                    and no shadow: docs/icon-switch.png, cropped to the bezel
//        SWITCH_STATE=off                            "O" pressed in and the lamp off, instead of "I" and lit
//        LAMP=on|off                                 the lamp on its own, whichever side is pressed in
//        SWITCH_LAYER=bezel|rocker|frame             only the bezel, only what's in its opening, or the
//                                                    bezel with its opening clear
//        SWITCH_LAYER=faces                          the rocker's two faces as flat textures, for a page to
//                                                    build it in 3D: OUT-up.png and OUT-down.png
//        SWITCH_LAYER=spill                          only the lamp's light round the rocker
//        OUT=path                                    where to write it, instead of docs/icon-switch.png
//
// A physical object: a glossy, see-through crimson rocker switch, lit from inside, with "I" pressed in.
// Its black bezel sits in a shallow well in a matte porcelain tile. The lit plastic runs along an LED
// scale (Pink → Rose → Raspberry → Ruby → Crimson), the darker reds are Crimson made darker in OKLCh,
// the bezel is machined black and the markings are warm white.
// The dark icon swaps the porcelain for dark graphite ceramic; the switch is the same in both.
// Top-down coordinates (y grows downward). Follows the macOS icon grid: 824-point body on a 1024 canvas.
import AppKit

let S: CGFloat = 1024
let body = CGRect(x: 100, y: 100, width: 824, height: 824)
let rgb = CGColorSpace(name: CGColorSpace.sRGB)!
func c(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff)/255, green: CGFloat((hex >> 8) & 0xff)/255, blue: CGFloat(hex & 0xff)/255, alpha: a) }
func grad(_ cs: [CGColor], _ l: [CGFloat]) -> CGGradient { CGGradient(colorsSpace: rgb, colors: cs as CFArray, locations: l)! }
func lin(_ x: CGContext, _ cs: [CGColor], _ l: [CGFloat], _ a: CGPoint, _ b: CGPoint) {
    x.drawLinearGradient(grad(cs, l), start: a, end: b, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]) }
func rad(_ x: CGContext, _ cs: [CGColor], _ l: [CGFloat], _ p: CGPoint, _ r: CGFloat, sy: CGFloat = 1) {
    x.saveGState(); x.translateBy(x: p.x, y: p.y); x.scaleBy(x: 1, y: sy)
    x.drawRadialGradient(grad(cs, l), startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: r, options: [.drawsAfterEndLocation]); x.restoreGState() }
func rr(_ r: CGRect, _ rd: CGFloat) -> CGPath { CGPath(roundedRect: r, cornerWidth: rd, cornerHeight: rd, transform: nil) }
func circle(_ r: CGFloat, _ cx: CGFloat, _ cy: CGFloat) -> CGPath { CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2*r, height: 2*r), transform: nil) }
func clip(_ x: CGContext, _ p: CGPath, _ f: () -> Void) { x.saveGState(); x.addPath(p); x.clip(); f(); x.restoreGState() }
func fill(_ x: CGContext, _ p: CGPath, _ col: CGColor) { x.addPath(p); x.setFillColor(col); x.fillPath() }
func innerShadow(_ x: CGContext, _ p: CGPath, dy: CGFloat, blur: CGFloat, _ col: CGColor, dx: CGFloat = 0) {
    clip(x, p) {
        let r = CGMutablePath(); r.addRect(p.boundingBoxOfPath.insetBy(dx: -200, dy: -200)); r.addPath(p)
        x.addPath(r); x.setShadow(offset: CGSize(width: dx, height: dy), blur: blur, color: col)
        x.setFillColor(c(0)); x.fillPath(using: .evenOdd) } }
func dropShadow(_ x: CGContext, _ p: CGPath, dy: CGFloat, blur: CGFloat, _ col: CGColor) {
    x.saveGState(); x.setShadow(offset: CGSize(width: 0, height: dy), blur: blur, color: col); fill(x, p, c(0x101012)); x.restoreGState() }
func grain(_ x: CGContext, _ alpha: CGFloat, seed: UInt64, in r: CGRect = body, count: Int = 60000) {
    var s = seed
    func rnd() -> CGFloat { s = s &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(s >> 33) / CGFloat(1 << 31) }
    for _ in 0..<count {
        let px = r.minX + rnd() * r.width, py = r.minY + rnd() * r.height
        x.setFillColor(rnd() > 0.5 ? c(0xffffff, alpha) : c(0x000000, alpha * 0.8))
        x.fill(CGRect(x: px, y: py, width: 1.6, height: 1.6)) } }
/// The LED scale: Pink to Crimson, blended through OKLCh.
func oklch(_ hex: UInt32) -> (Double, Double, Double) {
    func lin(_ v: Double) -> Double { v <= 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4) }
    let r = lin(Double((hex >> 16) & 0xff) / 255), g = lin(Double((hex >> 8) & 0xff) / 255), b = lin(Double(hex & 0xff) / 255)
    let l = cbrt(0.4122214708*r + 0.5363325363*g + 0.0514459929*b), m = cbrt(0.2119034982*r + 0.6806995451*g + 0.1073969566*b), s = cbrt(0.0883024619*r + 0.2817188376*g + 0.6299787005*b)
    let L = 0.2104542553*l + 0.7936177850*m - 0.0040720468*s, A = 1.9779984951*l - 2.4285922050*m + 0.4505937099*s, B = 0.0259040371*l + 0.7827717662*m - 0.8086757660*s
    return (L, hypot(A, B), atan2(B, A)) }
func fromOklch(_ L: Double, _ C: Double, _ h: Double) -> CGColor {
    let A = C * cos(h), B = C * sin(h)
    let l = pow(L + 0.3963377774*A + 0.2158037573*B, 3), m = pow(L - 0.1055613458*A - 0.0638541728*B, 3), s = pow(L - 0.0894841775*A - 1.2914855480*B, 3)
    func gam(_ v: Double) -> CGFloat { let x = max(0, min(1, v)); return CGFloat(x <= 0.0031308 ? 12.92 * x : 1.055 * pow(x, 1 / 2.4) - 0.055) }
    return CGColor(srgbRed: gam(4.0767416621*l - 3.3077115913*m + 0.2309699292*s), green: gam(-1.2684380046*l + 2.6097574011*m - 0.3413193965*s), blue: gam(-0.0041960863*l - 0.7034186147*m + 1.7076147010*s), alpha: 1) }
func ledColor(_ t: CGFloat) -> CGColor {
    let p = oklch(0xec4899), q = oklch(0xdc143c), f = Double(max(0, min(1, t)))
    var dh = q.2 - p.2; if dh > .pi { dh -= 2 * .pi } else if dh < -.pi { dh += 2 * .pi }
    return fromOklch(p.0 + (q.0 - p.0) * f, p.1 + (q.1 - p.1) * f, p.2 + dh * f) }

// MARK: Shared parts
/// APPEARANCE=dark draws the dark-mode variant: graphite ceramic instead of porcelain.
let dark = ProcessInfo.processInfo.environment["APPEARANCE"] == "dark"
func th(_ light: CGColor, _ darkColor: CGColor) -> CGColor { dark ? darkColor : light }
/// SWITCH_ONLY=1 draws the switch alone: no tile, no well, transparent around it.
let switchOnly = ProcessInfo.processInfo.environment["SWITCH_ONLY"] == "1"
/// The switch's other position: "O" pressed in, the lamp behind the plastic off.
let switchOff = switchOnly && ProcessInfo.processInfo.environment["SWITCH_STATE"] == "off"
/// The lamp, on its own: LAMP=on|off lights either position (by default it's off only with "O" in).
let lampOff = switchOnly && (ProcessInfo.processInfo.environment["LAMP"].map { $0 == "off" } ?? switchOff)
/// One part of the switch: the bezel, or the rocker in its opening (so a page can tip the rocker alone).
let layer = switchOnly ? ProcessInfo.processInfo.environment["SWITCH_LAYER"] ?? "all" : "all"
let drawBezel = ["all", "bezel", "frame"].contains(layer), drawRocker = !["bezel", "frame"].contains(layer)
/// "frame": the bezel with its opening left clear, for a page to put its own rocker behind.
let clearOpening = layer == "frame"
/// The crest's reflection, the sheen below it and the rim: left out of face textures (see render()).
let bakeReflections = layer != "faces"


func newCanvas() -> CGContext {
    let x = CGContext(data: nil, width: Int(S), height: Int(S), bitsPerComponent: 8, bytesPerRow: 0, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    x.translateBy(x: 0, y: S); x.scaleBy(x: 1, y: -1)
    return x }
let tile = rr(body, 185)
/// The tile: matte porcelain (or graphite ceramic in dark), grained, lit from above.
func porcelain(_ x: CGContext) {
    x.saveGState(); x.setShadow(offset: CGSize(width: 0, height: 12), blur: 26, color: c(0, 0.32))
    fill(x, tile, th(c(0xefede8), c(0x1f1f22))); x.restoreGState()
    clip(x, tile) {
        lin(x, dark ? [c(0x2e2e33), c(0x202023), c(0x161618)] : [c(0xfdfcfa), c(0xf2f0eb), c(0xe3e0d8)], [0, 0.55, 1], CGPoint(x: 0, y: body.minY), CGPoint(x: 0, y: body.maxY))
        rad(x, [c(0xffffff, dark ? 0.07 : 0.6), c(0xffffff, 0)], [0, 1], CGPoint(x: 512, y: body.minY + 120), 520, sy: 0.6)
        grain(x, dark ? 0.03 : 0.035, seed: 7) } }
func tileEdge(_ x: CGContext) {
    x.saveGState(); x.addPath(rr(body.insetBy(dx: 1.5, dy: 1.5), 183.5)); x.setLineWidth(3); x.setStrokeColor(c(0, dark ? 0.5 : 0.1)); x.strokePath(); x.restoreGState()
    x.saveGState(); x.addPath(rr(body.insetBy(dx: 4.5, dy: 4.5), 180.5)); x.setLineWidth(3); x.replacePathWithStrokedPath(); x.clip()
    lin(x, [c(0xffffff, dark ? 0.22 : 0.95), c(0xffffff, 0)], [0, 1], CGPoint(x: 0, y: body.minY), CGPoint(x: 0, y: body.minY + 180)); x.restoreGState() }
/// A shallow recess cut into the tile.
func well(_ x: CGContext, _ p: CGPath, depth: CGFloat = 1) {
    let b = p.boundingBoxOfPath
    clip(x, p) { lin(x, dark ? [c(0x121214), c(0x1b1b1e)] : [c(0xd8d4cb), c(0xe9e6df)], [0, 1], CGPoint(x: 0, y: b.minY), CGPoint(x: 0, y: b.maxY)) }
    innerShadow(x, p, dy: 8 * depth, blur: 14 * depth, th(c(0x2a2216, 0.38), c(0, 0.75)))
    x.saveGState(); x.translateBy(x: 0, y: 1.5); x.addPath(p); x.setLineWidth(2); x.setStrokeColor(c(0xffffff, dark ? 0.09 : 0.7)); x.strokePath(); x.restoreGState() }

func ring(_ x: CGContext, _ p: CGPath, width: CGFloat, _ f: () -> Void) {
    x.saveGState(); x.addPath(p); x.setLineWidth(width); x.replacePathWithStrokedPath(); x.clip(); f(); x.restoreGState() }

/// Crimson, darkened in OKLCh: k scales its lightness, keeping its hue.
func crimson(_ k: Double, _ a: CGFloat = 1) -> CGColor {
    let q = oklch(0xdc143c); return fromOklch(q.0 * k, q.1 * min(1, 0.55 + 0.45 * k), q.2).copy(alpha: a)! }
func led(_ t: CGFloat, _ a: CGFloat) -> CGColor { ledColor(t).copy(alpha: a)! }
func prisms(_ x: CGContext, _ r: CGRect, cell: CGFloat, sy: CGFloat = 1, alpha: CGFloat) {
    let ch = cell * sy
    var y = r.minY - ch
    while y < r.maxY + ch {
        var xx = r.minX - cell
        while xx < r.maxX + cell {
            let tl = CGPoint(x: xx, y: y), tr = CGPoint(x: xx + cell, y: y)
            let bl = CGPoint(x: xx, y: y + ch), br = CGPoint(x: xx + cell, y: y + ch)
            let m = CGPoint(x: xx + cell / 2, y: y + ch / 2)
            for (a, b, col) in [(tl, tr, c(0xffffff, alpha)), (bl, br, crimson(0.3, alpha * 1.1)),
                                (tl, bl, c(0xffffff, alpha * 0.45)), (tr, br, crimson(0.3, alpha * 0.5))] {
                x.move(to: a); x.addLine(to: b); x.addLine(to: m); x.closePath(); x.setFillColor(col); x.fillPath() }
            xx += cell }
        y += ch } }

// MARK: The icon

func render() -> CGImage {
    let x = newCanvas(); if !switchOnly { porcelain(x) }
    let col = ledColor(1)
    let b = CGRect(x: 512 - 214, y: 512 - 262, width: 428, height: 524)     // the black bezel
    let bezel = rr(b, 44)
    // The well: a shallow recess in the porcelain that the bezel sits in.
    if !switchOnly { well(x, rr(b.insetBy(dx: -28, dy: -28), 72)) }
    // On its own the switch has no shadow or spill of light: they'd show as a smudge on a page.
    if !switchOnly { clip(x, tile) {
        // The rocker's light spills onto the porcelain around the bezel.
        x.saveGState(); x.setShadow(offset: CGSize(width: 0, height: 10), blur: 90, color: col.copy(alpha: 0.18)!); fill(x, bezel, c(0x101012)); x.restoreGState()
        // Strong shadows.
        // The bezel's shadows: a long soft one below and a tight contact shadow.
        x.saveGState(); x.setShadow(offset: CGSize(width: 0, height: 26), blur: 34, color: th(c(0x1a1208, 0.5), c(0, 0.75))); fill(x, bezel, c(0x101012)); x.restoreGState()
        x.saveGState(); x.setShadow(offset: CGSize(width: 0, height: 4), blur: 5, color: c(0, 0.6)); fill(x, bezel, c(0x101012)); x.restoreGState() } }
    let o = b.insetBy(dx: 30, dy: 30)
    let opening = rr(o, 20)
    // The lamp's colour where it lights the bezel's lip: dimmed right down with the lamp off.
    let lip = lampOff ? crimson(0.3, 0.35) : col.copy(alpha: 0.65)!
    if drawBezel {
    // The bezel: matte black, lit from above, with a fine bevel.
    clip(x, bezel) {
        lin(x, [c(0x3a3a40), c(0x18181b), c(0x0a0a0b)], [0, 0.5, 1], CGPoint(x: 0, y: b.minY), CGPoint(x: 0, y: b.maxY))
        grain(x, 0.03, seed: 37, in: b, count: 9000)
        lin(x, [c(0, 0.4), c(0, 0), c(0, 0), c(0, 0.5)], [0, 0.08, 0.9, 1], CGPoint(x: b.minX, y: 0), CGPoint(x: b.maxX, y: 0)) }
    ring(x, rr(b.insetBy(dx: 1.5, dy: 1.5), 42.5), width: 3) {
        lin(x, [c(0xffffff, 0.55), c(0xffffff, 0), c(0xffffff, 0)], [0, 0.4, 1], CGPoint(x: 0, y: b.minY), CGPoint(x: 0, y: b.maxY)) }
    // The opening.
    if clearOpening { x.saveGState(); x.addPath(opening); x.setBlendMode(.clear); x.fillPath(); x.restoreGState() }
    else { fill(x, opening, c(0x0a0a0b)) }
    // Clip notches in the bezel, top and bottom, like a panel-mount switch.
    for (nx, ny) in [(b.minX + 96, b.minY), (b.maxX - 96, b.minY), (b.minX + 96, b.maxY), (b.maxX - 96, b.maxY)] {
        let notch = rr(CGRect(x: nx - 26, y: ny - (ny == b.minY ? 4 : 10), width: 52, height: 14), 4)
        clip(x, bezel) { fill(x, notch, c(0x0a0a0b)); innerShadow(x, notch, dy: 2, blur: 2, c(0, 0.8)) } }
    // The bezel's inner lip: dark at the top, catching the rocker's red light toward the bottom.
    ring(x, rr(o.insetBy(dx: -3, dy: -3), 23), width: 6) {
        lin(x, [c(0x000000, 0.7), crimson(0.3, lampOff ? 0.3 : 0.6), lip], [0, 0.4, 1], CGPoint(x: 0, y: o.minY), CGPoint(x: 0, y: o.maxY)) }
    }
    if drawRocker {

    // The rocker: two faces meeting at a ridge. "I" (top) is pressed in, so its face is short and
    // tilts back into the bezel; the "O" face stands proud toward us.
    let r = o.insetBy(dx: 8, dy: 8)
    let rk = rr(r, 14)
    let ridge = r.minY + r.height * 0.36
    let top = CGRect(x: r.minX, y: r.minY, width: r.width, height: ridge - r.minY)
    let low = CGRect(x: r.minX, y: ridge, width: r.width, height: r.maxY - ridge)
    // Light through the plastic, onto the bezel's opening (none with the lamp off).
    x.saveGState(); x.addPath(opening); x.clip()
    if !lampOff && layer != "faces" { x.setShadow(offset: .zero, blur: 30, color: col.copy(alpha: 0.7)!) }
    fill(x, rk, col); x.restoreGState()
    if layer == "spill" {
        x.saveGState(); x.addPath(rk); x.setBlendMode(.clear); x.fillPath(); x.restoreGState()
        return x.makeImage()! }
    // "O" pressed: the same rocker turned the other way, drawn mirrored top to bottom. The markings
    // are drawn after, the right way up.
    x.saveGState()
    if switchOff { x.translateBy(x: 0, y: 2 * r.midY); x.scaleBy(x: 1, y: -1) }
    clip(x, rk) {
        // Pressed face: deeper red, darkest at the top where it goes down under the bezel.
        lin(x, [crimson(0.32), crimson(0.55), crimson(0.8), crimson(0.95)], [0, 0.28, 0.72, 1], CGPoint(x: 0, y: r.minY), CGPoint(x: 0, y: ridge))
        // Raised face: lit from inside, brightest around the middle where the lamp is.
        x.saveGState(); x.clip(to: low)
        lin(x, [ledColor(0.75), col, crimson(0.85), crimson(0.72)], [0, 0.18, 0.72, 1], CGPoint(x: 0, y: ridge), CGPoint(x: 0, y: r.maxY))
        rad(x, [led(0, 0.75), led(0.25, 0.5), led(0.5, 0.2), led(0.75, 0)], [0, 0.3, 0.65, 1],
            CGPoint(x: r.midX, y: low.minY + low.height * 0.56), r.width * 0.52, sy: 1.1)
        // Light pools along the bottom edge inside the plastic, as it does in a thick clear moulding.
        lin(x, [led(0.25, 0), led(0.25, 0.45)], [0, 1], CGPoint(x: 0, y: r.maxY - 40), CGPoint(x: 0, y: r.maxY - 6))
        x.restoreGState()
        // See-through: the walls of the housing inside, as soft darker shapes behind the plastic.
        x.saveGState(); x.clip(to: low)
        for (wx, w) in [(r.minX + 30, CGFloat(26)), (r.maxX - 56, CGFloat(26))] {
            lin(x, [crimson(0.4, 0), crimson(0.4, 0.22), crimson(0.4, 0)], [0, 0.5, 1], CGPoint(x: wx, y: 0), CGPoint(x: wx + w, y: 0)) }
        x.restoreGState()
        // The moulded prism texture, soft: square on the raised face, foreshortened on the pressed one.
        x.saveGState(); x.clip(to: low); prisms(x, low, cell: 15, alpha: 0.085); x.restoreGState()
        x.saveGState(); x.clip(to: top); prisms(x, top, cell: 15, sy: 0.7, alpha: 0.075); x.restoreGState()
        // The sides curve away, deeper red.
        lin(x, [crimson(0.4, 0.6), crimson(0.4, 0), crimson(0.4, 0), crimson(0.4, 0.65)], [0, 0.09, 0.91, 1], CGPoint(x: r.minX, y: 0), CGPoint(x: r.maxX, y: 0))
        // The ridge: the pressed face's lower edge, a dark step, then the crest of the raised face
        // catching a bright reflection. Face textures leave out these reflections, which depend on
        // the angle: the page draws them over the faces so they turn with the rocker.
        if bakeReflections {
        lin(x, [c(0, 0), c(0, 0.35), c(0xffffff, 0.95), c(0xffffff, 0.3), c(0xffffff, 0)], [0, 0.3, 0.45, 0.65, 1],
            CGPoint(x: 0, y: ridge - 10), CGPoint(x: 0, y: ridge + 18))
        // Gloss on the raised face: a broad soft sheen below the crest...
        x.saveGState(); x.clip(to: CGRect(x: r.minX, y: ridge + 16, width: r.width, height: r.height))
        lin(x, [c(0xffffff, 0.3), c(0xffffff, 0.07), c(0xffffff, 0)], [0, 0.45, 1], CGPoint(x: 0, y: ridge + 16), CGPoint(x: 0, y: ridge + 150))
        x.restoreGState() }
        // ...and a soft reflection of the light on the pressed face.
        x.saveGState(); x.clip(to: top)
        rad(x, [c(0xffffff, 0.26), c(0xffffff, 0.1), c(0xffffff, 0)], [0, 0.55, 1],
            CGPoint(x: r.midX, y: r.minY + top.height * 0.3), r.width * 0.46, sy: 0.32)
        x.restoreGState()
        // The pressed face sits down in the bezel: a deep shadow from the bezel's top lip.
        innerShadow(x, rk, dy: 18, blur: 20, c(0, 0.75))
        // The lamp off: the plastic only shows what light falls on it from outside.
        if lampOff { fill(x, rk, c(0x1c0208, 0.5)) } }
    // A clear-coat rim all round, brighter where the raised face meets the light.
    if bakeReflections { ring(x, rr(r.insetBy(dx: 1, dy: 1), 13), width: 2) {
        lin(x, [c(0xffffff, 0.15), c(0xffffff, 0.15), lampOff ? c(0xffffff, 0.3) : led(0, 0.6), c(0xffffff, 0.3)], [0, 0.34, 0.45, 1], CGPoint(x: 0, y: r.minY), CGPoint(x: 0, y: r.maxY)) } }
    x.restoreGState()

    // The markings, lit from behind: "I" on the pressed face, "O" on the raised one.
    // With the lamp off they're plain paint: no glow.
    func glowFill(_ p: CGPath, evenOdd: Bool = false, dim: CGFloat = 1) {
        x.saveGState()
        if !lampOff { x.setShadow(offset: .zero, blur: 18, color: led(0, 0.95 * dim)) }
        x.addPath(p); x.setFillColor(c(0xf6f4ef, lampOff ? 0.62 * dim : dim)); evenOdd ? x.fillPath(using: .evenOdd) : x.fillPath(); x.restoreGState() }
    let iH = top.height - 74
    if switchOff {
        // The same markings as with "I" in, turned with the rocker: each sits at the same true distance
        // from the ridge, so a page can tip one face to the other without anything moving on it.
        // "I" stands full length on the raised upper face; "O" is pressed in, so it's foreshortened.
        let k = (ridge - r.minY) / (r.maxY - ridge)       // a pressed face's height over a raised one's
        let ridgeOff = r.maxY - (ridge - r.minY)          // where the ridge is with "O" in
        let iFar = (ridge - r.minY - 40) / k, iNear = (ridge - r.minY - 40 - iH) / k
        glowFill(rr(CGRect(x: r.midX - 9, y: ridgeOff - iFar, width: 18, height: iFar - iNear), 9), dim: 0.92)
        let oc = CGPoint(x: r.midX, y: ridgeOff + low.height * 0.55 * k)
        let squash = CGAffineTransform(translationX: oc.x, y: oc.y).scaledBy(x: 1, y: k).translatedBy(x: -oc.x, y: -oc.y)
        let oRing = CGMutablePath(); oRing.addPath(circle(50, oc.x, oc.y), transform: squash); oRing.addPath(circle(33, oc.x, oc.y), transform: squash)
        glowFill(oRing, evenOdd: true)
    } else {
        glowFill(rr(CGRect(x: r.midX - 9, y: r.minY + 40, width: 18, height: iH), 9), dim: 0.92)
        let oc = CGPoint(x: r.midX, y: low.minY + low.height * 0.55)
        let oRing = CGMutablePath(); oRing.addPath(circle(50, oc.x, oc.y)); oRing.addPath(circle(33, oc.x, oc.y))
        glowFill(oRing, evenOdd: true)
    }
    }
    if !switchOnly { tileEdge(x) }
    return x.makeImage()! }

// MARK: Output

func png(_ image: CGImage, size: Int) -> Data {
    let ctx = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: rgb,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.interpolationQuality = .high
    ctx.draw(image, in: CGRect(x: 0, y: 0, width: size, height: size))
    return NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])! }

let master = render()
if switchOnly {
    let outPath = ProcessInfo.processInfo.environment["OUT"] ?? "switch"
    if layer == "faces" {
        // Each face as drawn, from the rocker's edge to the ridge (image rows run top down). The page
        // stretches each back to its true length and tips it in 3D, which foreshortens it to this again.
        let r = CGRect(x: 336, y: 288, width: 352, height: 448)
        let ridge = r.minY + r.height * (switchOff ? 0.64 : 0.36)
        for (name, rect) in [("up", CGRect(x: r.minX, y: r.minY, width: r.width, height: ridge - r.minY)),
                             ("down", CGRect(x: r.minX, y: ridge, width: r.width, height: r.maxY - ridge))] {
            let url = URL(fileURLWithPath: "\(outPath)-\(name).png")
            try NSBitmapImageRep(cgImage: master.cropping(to: rect.integral)!).representation(using: .png, properties: [:])!.write(to: url)
            print("Wrote \(url.path)") }
        exit(0)
    }
    // Cropped to the bezel (image rows run top down).
    let crop = master.cropping(to: CGRect(x: 512 - 214, y: 250, width: 428, height: 524))!
    let out = ProcessInfo.processInfo.environment["OUT"].map { URL(fileURLWithPath: $0) }
        ?? URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("docs/icon-switch.png")
    try NSBitmapImageRep(cgImage: crop).representation(using: .png, properties: [:])!.write(to: out)
    print("Wrote \(out.path)")
    exit(0)
}
let iconDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
let name = dark ? "AppIcon-Dark" : "AppIcon"
let iconset = FileManager.default.temporaryDirectory.appendingPathComponent("\(name).iconset")
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try png(master, size: base).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try png(master, size: base * 2).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png")) }
try png(master, size: 1024).write(to: iconDir.deletingLastPathComponent().appendingPathComponent(dark ? "docs/icon-dark.png" : "docs/icon.png"))
let task = Process()
task.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
task.arguments = ["-c", "icns", iconset.path, "-o", iconDir.appendingPathComponent("\(name).icns").path]
try task.run()
task.waitUntilExit()
print(task.terminationStatus == 0 ? "Wrote \(name).icns" : "iconutil failed")
