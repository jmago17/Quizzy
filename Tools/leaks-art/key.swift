import AppKit
// key <in> <out> <maxSide>: quita fondo magenta (suave), limpia el tinte del borde, recorta y reduce.
let a = CommandLine.arguments
let src = NSImage(contentsOfFile: a[1])!.cgImage(forProposedRect: nil, context: nil, hints: nil)!
let W = src.width, H = src.height
var px = [UInt8](repeating: 0, count: W * H * 4)
let cs = CGColorSpaceCreateDeviceRGB()
let ctx = CGContext(data: &px, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
ctx.draw(src, in: CGRect(x: 0, y: 0, width: W, height: H))
var minX = W, minY = H, maxX = -1, maxY = -1
for y in 0..<H { for x in 0..<W {
    let i = (y * W + x) * 4
    var r = Double(px[i]), g = Double(px[i+1]), b = Double(px[i+2]), al = Double(px[i+3])
    if al > 0 { r = r * 255 / al; g = g * 255 / al; b = b * 255 / al }
    // «magenta-idad»: rojo y azul altos, verde bajo.
    let m = min(r, b) - g
    var alpha = al / 255
    if m > 120 && r > 150 && b > 150 { alpha = 0 }
    else if m > 40 && r > 110 && b > 110 {
        let k = (m - 40) / 80            // 0…1 hacia magenta
        alpha *= max(0, 1 - k)
        // quitar el tinte magenta: bajar r y b hacia g
        let lim = g + (min(r, b) - g) * (1 - k)
        r = min(r, max(lim, g)); b = min(b, max(lim, g))
    }
    let A = alpha
    px[i] = UInt8(max(0, min(255, r * A))); px[i+1] = UInt8(max(0, min(255, g * A))); px[i+2] = UInt8(max(0, min(255, b * A))); px[i+3] = UInt8(max(0, min(255, A * 255)))
    if A > 0.06 { minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y) }
}}
let full = ctx.makeImage()!
// CGContext tiene el origen abajo: y de los datos crece hacia abajo en memoria (fila 0 = arriba).
let crop = full.cropping(to: CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1))!
let maxSide = Double(a[3])!
let s = min(1, maxSide / Double(max(crop.width, crop.height)))
let ow = Int(Double(crop.width) * s), oh = Int(Double(crop.height) * s)
let out = CGContext(data: nil, width: ow, height: oh, bitsPerComponent: 8, bytesPerRow: 0, space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
out.interpolationQuality = .high
out.draw(crop, in: CGRect(x: 0, y: 0, width: ow, height: oh))
try! NSBitmapImageRep(cgImage: out.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
print("\(a[2]) \(ow)x\(oh) aspect=\(String(format: "%.3f", Double(ow)/Double(oh))) crop=\(minX),\(minY) \(maxX-minX+1)x\(maxY-minY+1) of \(W)x\(H)")
