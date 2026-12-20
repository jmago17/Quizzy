import AppKit
// recolor <tarjeta.png> <ficha.png> <out.png>: pinta la tarjeta de caramelo (hecha en coral) con el color de la ficha de un juego.
// Por píxel, en HSB: tono = el de la ficha; saturación y brillo escalados por (ficha/tarjeta) medidos en una zona lisa.
// Los brillos (poca saturación, mucho brillo) siguen siendo blancos. El alfa no se toca.
func load(_ p: String) -> (px: [UInt8], w: Int, h: Int) {
    let im = NSImage(contentsOfFile: p)!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
    let w = im.width, h = im.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(im, in: CGRect(x: 0, y: 0, width: w, height: h))
    return (px, w, h)
}
func rgb(_ px: [UInt8], _ i: Int) -> (Double, Double, Double) {
    let a = Double(px[i+3]); guard a > 0 else { return (0,0,0) }
    return (Double(px[i]) / a, Double(px[i+1]) / a, Double(px[i+2]) / a)
}
func hsb(_ c: (Double, Double, Double)) -> (Double, Double, Double) {
    let mx = max(c.0, c.1, c.2), mn = min(c.0, c.1, c.2), d = mx - mn
    var h = 0.0
    if d > 0 { if mx == c.0 { h = ((c.1 - c.2) / d).truncatingRemainder(dividingBy: 6) } else if mx == c.1 { h = (c.2 - c.0) / d + 2 } else { h = (c.0 - c.1) / d + 4 }; h /= 6; if h < 0 { h += 1 } }
    return (h, mx > 0 ? d / mx : 0, mx)
}
func fromHSB(_ h: Double, _ s: Double, _ b: Double) -> (Double, Double, Double) {
    let i = floor(h * 6), f = h * 6 - i, p = b * (1 - s), q = b * (1 - f * s), t = b * (1 - (1 - f) * s)
    switch Int(i) % 6 { case 0: return (b,t,p); case 1: return (q,b,p); case 2: return (p,b,t); case 3: return (p,q,b); case 4: return (t,p,b); default: return (b,p,q) }
}
// Color medio de una zona lisa: filas 55–70 %, columnas 30–70 % (por debajo del brillo, lejos del bisel).
func mid(_ im: (px: [UInt8], w: Int, h: Int)) -> (Double, Double, Double) {
    var r = 0.0, g = 0.0, b = 0.0, n = 0.0
    for y in Int(Double(im.h) * 0.55)..<Int(Double(im.h) * 0.70) { for x in Int(Double(im.w) * 0.3)..<Int(Double(im.w) * 0.7) {
        let i = (y * im.w + x) * 4; guard im.px[i+3] > 250 else { continue }
        let c = rgb(im.px, i); r += c.0; g += c.1; b += c.2; n += 1 } }
    return (r / n, g / n, b / n)
}
let a = CommandLine.arguments
var card = load(a[1]); let tile = load(a[2])
let src = hsb(mid(card)), dst = hsb(mid(tile))
let ks = dst.1 / src.1, kb = dst.2 / src.2
for i in stride(from: 0, to: card.px.count, by: 4) where card.px[i+3] > 0 {
    let c = hsb(rgb(card.px, i))
    // Brillo: escalado en el tono medio y las sombras; hacia el blanco se deja como está, para no agrisar los reflejos.
    let t = max(0, min(1, (c.2 - src.2) / (1 - src.2)))   // 0 en el tono medio, 1 en blanco puro
    let b = min(1, c.2 * kb * (1 - t) + c.2 * t)
    let o = fromHSB(dst.0, min(1, c.1 * ks), b)
    let al = Double(card.px[i+3])
    card.px[i] = UInt8(max(0, min(255, (o.0 * al).rounded()))); card.px[i+1] = UInt8(max(0, min(255, (o.1 * al).rounded()))); card.px[i+2] = UInt8(max(0, min(255, (o.2 * al).rounded())))
}
let ctx = CGContext(data: &card.px, width: card.w, height: card.h, bitsPerComponent: 8, bytesPerRow: card.w * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
try! NSBitmapImageRep(cgImage: ctx.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
print(a[3], String(format: "tono %.2f→%.2f  sat ×%.2f  brillo ×%.2f", src.0, dst.0, ks, kb))
