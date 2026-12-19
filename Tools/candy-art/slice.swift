import AppKit
// slice <in> <out> <alto_px>: limpia el halo y las motas (alfa < 150 fuera, > 230 entero), recorta al borde de la ficha y
// la reduce a <alto_px> de alto. Para las fichas de caramelo de Codex (BRIEF.md), que traen halo aunque se pidió que no.
let a = CommandLine.arguments
let src = NSImage(contentsOfFile: a[1])!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let W = src.width, H = src.height
var px = [UInt8](repeating: 0, count: W * H * 4)
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: &px, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(src, in: CGRect(x: 0, y: 0, width: W, height: H))
var minX = W, minY = H, maxX = -1, maxY = -1
for y in 0..<H { for x in 0..<W {
    let i = (y * W + x) * 4
    let al = Double(px[i+3])
    let k = max(0, min(1, (al - 150) / 80))
    for c in 0..<3 { let v = al > 0 ? Double(px[i+c]) * 255 / al : 0; px[i+c] = UInt8(max(0, min(255, v * k))) }
    px[i+3] = UInt8(k * 255)
    if k > 0.5 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
}}
let full = ctx.makeImage()!
let crop = full.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))!
let outH = Int(a[3])!
let outW = Int((Double(crop.width) * Double(outH) / Double(crop.height)).rounded())
let o = CGContext(data: nil, width: outW, height: outH, bitsPerComponent: 8, bytesPerRow: outW * 4, space: cs,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
o.interpolationQuality = .high
o.draw(crop, in: CGRect(x: 0, y: 0, width: outW, height: outH))
let rep = NSBitmapImageRep(cgImage: o.makeImage()!)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
print(a[2], outW, outH, "recorte", crop.width, crop.height)
