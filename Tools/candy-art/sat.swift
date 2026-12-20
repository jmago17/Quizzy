import AppKit
import CoreImage
// sat <in> <out> <factor>: sube la saturación (CIColorControls) conservando el alfa. 1 = igual.
let a = CommandLine.arguments
let img = CIImage(contentsOf: URL(fileURLWithPath: a[1]))!
let f = CIFilter(name: "CIColorControls")!
f.setValue(img, forKey: kCIInputImageKey); f.setValue(Double(a[3])!, forKey: kCIInputSaturationKey)
let ctx = CIContext()
let cg = ctx.createCGImage(f.outputImage!, from: img.extent)!
try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[2]))
