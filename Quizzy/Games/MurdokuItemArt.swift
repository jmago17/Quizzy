#if os(iOS)
//
//  MurdokuItemArt.swift — Kuizzy
//  Dibujo de cada objeto de Sabueso, en un lienzo de 44×44 y pensado para ir sobre marfil
//  (`MurdokuItemTile`). Como en los retratos, manda la silueta: en las notas miden unos 12 puntos.
//

import SwiftUI

struct MurdokuItemArt: View {
    let kind: MurdokuPuzzle.Item.Kind

    var body: some View {
        Canvas { context, size in
            // El margen va dentro del lienzo: `Canvas` recorta lo que se sale (puntas en diagonal).
            context.scaleBy(x: size.width / 56, y: size.height / 56)
            context.translateBy(x: 6, y: 6)
            Pen(c: context).draw(kind)
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

private struct Pen {
    var c: GraphicsContext

    private static func hex(_ v: UInt32) -> Color {
        Color(red: Double(v >> 16) / 255, green: Double(v >> 8 & 255) / 255, blue: Double(v & 255) / 255)
    }
    private let ink = hex(0x2B2A30), steel = hex(0x5E7282), shine = hex(0x93A8B5), wood = hex(0x7A4526)
    private let bark = hex(0x54301B), red = hex(0xB0412F), gold = hex(0xAD7512), brass = hex(0x7E5208)
    private let green = hex(0x2F7355), blue = hex(0x31608F), cream = hex(0xFFFBF0), rope = hex(0x94622B), flame = hex(0xE8761B)

    // MARK: Trazos

    private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
    private func line(_ color: Color, _ w: CGFloat, _ points: CGPoint...) {
        var path = Path(); path.addLines(points)
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round))
    }
    private func flat(_ color: Color, _ w: CGFloat, _ a: CGPoint, _ b: CGPoint) {
        var path = Path(); path.addLines([a, b])
        c.stroke(path, with: .color(color), lineWidth: w)
    }
    private func shape(_ color: Color, _ build: (inout Path) -> Void) {
        var path = Path(); build(&path); path.closeSubpath()
        c.fill(path, with: .color(color))
    }
    private func curve(_ color: Color, _ w: CGFloat, dash: [CGFloat] = [], _ build: (inout Path) -> Void) {
        var path = Path(); build(&path)
        c.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: w, lineCap: dash.isEmpty ? .round : .butt, lineJoin: .round, dash: dash))
    }
    private func poly(_ color: Color, _ points: CGPoint...) { shape(color) { $0.addLines(points) } }
    private func oval(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) {
        c.fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(color))
    }
    private func ring(_ color: Color, _ w: CGFloat, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat) {
        c.stroke(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), with: .color(color), lineWidth: w)
    }
    private func box(_ color: Color, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 2) {
        c.fill(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(color))
    }
    private func frame(_ color: Color, _ lw: CGFloat, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat = 2) {
        c.stroke(Path(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerRadius: r), with: .color(color), lineWidth: lw)
    }
    /// Lo mismo girado alrededor del centro: los objetos largos van en diagonal para llenar la ficha.
    private func turned(_ degrees: Double, _ scale: CGFloat = 1) -> Pen {
        var copy = self
        copy.c.translateBy(x: 22, y: 22)
        copy.c.rotate(by: .degrees(degrees))
        copy.c.scaleBy(x: scale, y: scale)
        copy.c.translateBy(x: -22, y: -22)
        return copy
    }

    // MARK: Objetos

    func draw(_ kind: MurdokuPuzzle.Item.Kind) {
        switch kind {
        case .knife: turned(45).knife()
        case .dagger: turned(45).dagger()
        case .letterOpener: letterOpener()
        case .scissors: scissors()
        case .pistol: pistol()
        case .crossbow: crossbow()
        case .rope: ropeCoil()
        case .cable: cable()
        case .belt: belt()
        case .poison: poison()
        case .goblet: goblet()
        case .vase: vase()
        case .candelabra: candelabra()
        case .statuette: statuette()
        case .hammer: turned(40, 0.88).hammer()
        case .wrench: turned(45).wrench()
        case .axe: turned(35, 0.88).axe()
        case .shovel: turned(40, 0.88).shovel()
        case .cane: turned(30).cane()
        case .umbrella: turned(-20).umbrella()
        case .syringe: turned(45, 0.9).syringe()
        case .pan: turned(45, 0.92).pan()
        case .spotlight: spotlight()
        case .anchor: anchor()
        }
    }

    private func knife() {
        shape(steel) { $0.move(to: p(18, 25)); $0.addLine(to: p(18, -3)); $0.addQuadCurve(to: p(28, 14), control: p(27, 3)); $0.addLine(to: p(28, 25)) }
        flat(shine, 2.5, p(20.5, 4), p(20.5, 25))
        line(bark, 8, p(22, 30), p(22, 43))
        oval(gold, 22, 32, 1.4, 1.4); oval(gold, 22, 40, 1.4, 1.4)
    }
    private func dagger() {
        poly(steel, p(22, -5), p(27, 4), p(26, 25), p(18, 25), p(17, 4))
        poly(shine, p(22, -5), p(22, 25), p(18, 25), p(17, 4))
        line(gold, 4.5, p(11, 26), p(33, 26))
        line(red, 6, p(22, 30), p(22, 38))
        oval(gold, 22, 43, 4, 4)
    }
    private func letterOpener() {
        box(cream, 5, 14, 34, 24); frame(ink, 1.8, 5, 14, 34, 24)
        curve(ink, 1.8) { $0.addLines([p(5.5, 15), p(22, 28), p(38.5, 15)]) }
        let t = turned(48)
        t.poly(red, p(22, -5), p(25.5, 3), p(24.5, 28), p(19.5, 28), p(18.5, 3))
        t.line(ink, 6, p(22, 30), p(22, 43))
    }
    private func scissors() {
        poly(steel, p(9, 2), p(14, 4), p(26, 25), p(20, 27))
        poly(shine, p(35, 2), p(30, 4), p(18, 25), p(24, 27))
        ring(red, 4.5, 12.5, 34, 5.5, 6); ring(red, 4.5, 31.5, 34, 5.5, 6)
        line(red, 4.5, p(20, 25), p(16, 29)); line(red, 4.5, p(24, 25), p(28, 29))
        oval(ink, 22, 22, 1.8, 1.8)
    }
    private func pistol() {
        poly(bark, p(27, 19), p(38, 19), p(41, 38), p(30, 38))
        box(ink, 3, 9, 37, 12, 2)
        box(steel, 3, 11, 20, 3, 1)
        box(ink, 5, 6, 3, 4, 1)
        curve(ink, 2.6) { $0.move(to: p(17, 20)); $0.addQuadCurve(to: p(29, 28), control: p(17, 30)) }
        line(ink, 2, p(24, 21), p(22.5, 25))
    }
    private func crossbow() {
        curve(ink, 1.4) { $0.addLines([p(5, 20), p(22, 27), p(39, 20)]) }
        line(bark, 6, p(22, 13), p(22, 40))
        curve(red, 5) { $0.move(to: p(5, 20)); $0.addCurve(to: p(39, 20), control1: p(9, 6), control2: p(35, 6)) }
        line(steel, 2.4, p(22, 5), p(22, 26))
        poly(ink, p(22, 0), p(26.5, 8), p(17.5, 8))
    }
    private func ropeCoil() {
        curve(rope, 6) { $0.move(to: p(30, 27)); $0.addQuadCurve(to: p(38, 41), control: p(39, 32)) }
        ring(rope, 6, 20, 18, 14.5, 13); ring(bark, 1.6, 20, 18, 11, 9.5)
        ring(rope, 4.5, 20, 18, 7.5, 6.3)
        c.stroke(Path(ellipseIn: CGRect(x: 5.5, y: 5, width: 29, height: 26)), with: .color(bark), style: StrokeStyle(lineWidth: 5, dash: [1.3, 4.4]))
        line(red, 4, p(16, 27), p(16, 36)); line(red, 4, p(21, 27.5), p(21, 36.5))
    }
    private func cable() {
        curve(ink, 3.6) { $0.move(to: p(22, 24)); $0.addCurve(to: p(12, 37), control1: p(22, 33), control2: p(3, 27)); $0.addCurve(to: p(40, 35), control1: p(20, 46), control2: p(30, 24)) }
        flat(steel, 3.4, p(16.5, 1), p(16.5, 9)); flat(steel, 3.4, p(27.5, 1), p(27.5, 9))
        shape(blue) { $0.move(to: p(11, 8)); $0.addLine(to: p(33, 8)); $0.addLine(to: p(33, 15)); $0.addQuadCurve(to: p(25, 25), control: p(33, 24)); $0.addLine(to: p(19, 25)); $0.addQuadCurve(to: p(11, 15), control: p(11, 24)) }
    }
    private func belt() {
        box(wood, 1, 14, 42, 16, 3)
        curve(cream, 1, dash: [2.5, 2]) { $0.addLines([p(2, 17), p(42, 17)]) }
        curve(cream, 1, dash: [2.5, 2]) { $0.addLines([p(2, 27), p(42, 27)]) }
        frame(gold, 5, 9, 9, 20, 26, 4)
        line(brass, 3.4, p(11, 22), p(31, 22))
        oval(ink, 36, 22, 1.8, 1.8)
    }
    private func poison() {
        box(bark, 16, 1, 12, 7, 2)
        box(green, 17.5, 7, 9, 10, 1)
        shape(green) { $0.move(to: p(17.5, 13)); $0.addQuadCurve(to: p(8, 25), control: p(8, 16)); $0.addLine(to: p(8, 38)); $0.addQuadCurve(to: p(12, 42), control: p(8, 42)); $0.addLine(to: p(32, 42)); $0.addQuadCurve(to: p(36, 38), control: p(36, 42)); $0.addLine(to: p(36, 25)); $0.addQuadCurve(to: p(26.5, 13), control: p(36, 16)) }
        oval(cream, 22, 26.5, 8, 7); box(cream, 17.5, 31, 9, 6.5, 1.5)
        oval(ink, 18.8, 27, 2.3, 2.5); oval(ink, 25.2, 27, 2.3, 2.5)
        flat(ink, 1.1, p(20.5, 33.5), p(20.5, 37)); flat(ink, 1.1, p(23.5, 33.5), p(23.5, 37))
    }
    private func goblet() {
        shape(gold) { $0.move(to: p(8, 6)); $0.addLine(to: p(36, 6)); $0.addCurve(to: p(22, 27), control1: p(36, 20), control2: p(30, 26)); $0.addCurve(to: p(8, 6), control1: p(14, 26), control2: p(8, 20)) }
        oval(brass, 22, 6.5, 14, 4.5); oval(red, 22, 7, 11.5, 3)
        line(gold, 4.5, p(22, 26), p(22, 37))
        oval(brass, 22, 30, 4, 2.5)
        line(gold, 5, p(12, 40), p(32, 40))
    }
    private func vase() {
        ring(blue, 3, 10, 17, 5, 6); ring(blue, 3, 34, 17, 5, 6)
        shape(blue) { $0.move(to: p(15, 5)); $0.addLine(to: p(29, 5)); $0.addLine(to: p(27, 13)); $0.addCurve(to: p(28, 42), control1: p(42, 22), control2: p(33, 36)); $0.addLine(to: p(16, 42)); $0.addCurve(to: p(17, 13), control1: p(11, 36), control2: p(2, 22)) }
        line(blue, 4, p(14, 4), p(30, 4))
        curve(cream, 2.4) { $0.addLines([p(10.5, 26), p(14.3, 21), p(18.1, 26), p(22, 21), p(25.9, 26), p(29.7, 21), p(33.5, 26)]) }
        flat(cream, 1.8, p(13, 31), p(31, 31))
    }
    private func candelabra() {
        curve(gold, 3.8) { $0.move(to: p(7, 19)); $0.addQuadCurve(to: p(22, 30), control: p(7, 30)); $0.addQuadCurve(to: p(37, 19), control: p(37, 30)) }
        line(gold, 4, p(22, 19), p(22, 38))
        line(brass, 5, p(13, 40.5), p(31, 40.5))
        for (x, y) in [(7.0, 18.0), (22, 16), (37, 18)] as [(CGFloat, CGFloat)] {
            flat(red, 5, p(x, y - 8.5), p(x, y))
            line(brass, 3, p(x - 3.5, y + 1), p(x + 3.5, y + 1))
            shape(flame) { $0.move(to: p(x, y - 17)); $0.addQuadCurve(to: p(x, y - 8.5), control: p(x + 6, y - 9)); $0.addQuadCurve(to: p(x, y - 17), control: p(x - 6, y - 9)) }
        }
    }
    private func statuette() {
        // Gato egipcio sentado sobre un pedestal.
        box(ink, 9, 36, 26, 7, 1.5)
        curve(gold, 3.2) { $0.move(to: p(30, 33)); $0.addQuadCurve(to: p(35, 23), control: p(38, 32)) }
        shape(gold) { $0.move(to: p(18, 14)); $0.addLine(to: p(26, 14)); $0.addCurve(to: p(31, 36), control1: p(27, 22), control2: p(33, 27)); $0.addLine(to: p(14, 36)); $0.addCurve(to: p(18, 14), control1: p(14, 28), control2: p(17, 22)) }
        poly(gold, p(14, 1), p(20, 5), p(24, 5), p(30, 1), p(30, 11), p(25, 17), p(19, 17), p(14, 11))
        oval(ink, 18.8, 9.5, 1.5, 1.2); oval(ink, 25.2, 9.5, 1.5, 1.2)
        line(blue, 3.4, p(18.5, 19), p(26, 19))
        flat(brass, 1.6, p(21.5, 25), p(21.5, 36))
    }
    private func hammer() {
        line(wood, 5.5, p(22, 12), p(22, 45))
        shape(steel) { $0.move(to: p(8, 0)); $0.addLine(to: p(27, 0)); $0.addQuadCurve(to: p(39, 9), control: p(36, 0)); $0.addQuadCurve(to: p(27, 12), control: p(31, 7)); $0.addLine(to: p(8, 12)) }
        box(ink, 5, -1.5, 6, 15, 1.5)
    }
    private func wrench() {
        line(steel, 7, p(22, 13), p(22, 34))
        c.stroke(Path { $0.addArc(center: p(22, 3), radius: 7.5, startAngle: .degrees(-25), endAngle: .degrees(205), clockwise: false) },
                 with: .color(steel), style: StrokeStyle(lineWidth: 7))
        flat(shine, 2, p(22, 16), p(22, 31))
        ring(steel, 5, 22, 39, 5.5, 5.5)
    }
    private func axe() {
        line(wood, 5, p(20, 0), p(20, 46))
        shape(steel) { $0.move(to: p(16, 4)); $0.addLine(to: p(24, 4)); $0.addQuadCurve(to: p(37, -3), control: p(31, 3)); $0.addQuadCurve(to: p(37, 23), control: p(45, 10)); $0.addQuadCurve(to: p(24, 15), control: p(31, 16)); $0.addLine(to: p(16, 15)) }
        curve(shine, 2.6) { $0.move(to: p(37, -1)); $0.addQuadCurve(to: p(37, 21), control: p(43, 10)) }
    }
    private func shovel() {
        line(wood, 4.5, p(22, 0), p(22, 24))
        line(red, 4.5, p(15.5, -3), p(28.5, -3))
        shape(steel) { $0.move(to: p(12, 21)); $0.addLine(to: p(32, 21)); $0.addLine(to: p(32, 33)); $0.addQuadCurve(to: p(22, 49), control: p(31, 43)); $0.addQuadCurve(to: p(12, 33), control: p(13, 43)) }
        flat(shine, 2.4, p(22, 24), p(22, 40))
    }
    private func cane() {
        curve(bark, 5.6) { $0.move(to: p(27, 44)); $0.addLine(to: p(27, 9)); $0.addArc(center: p(19, 9), radius: 8, startAngle: .degrees(0), endAngle: .degrees(170), clockwise: true) }
        flat(gold, 6.4, p(27, 14), p(27, 18)); flat(ink, 6.4, p(27, 41), p(27, 47))
    }
    private func umbrella() {
        curve(bark, 3.4) { $0.move(to: p(22, 4)); $0.addLine(to: p(22, 36)); $0.addArc(center: p(26.5, 36), radius: 4.5, startAngle: .degrees(180), endAngle: .degrees(10), clockwise: true) }
        line(ink, 2.6, p(22, 0), p(22, 5))
        shape(red) { $0.move(to: p(2, 23)); $0.addCurve(to: p(42, 23), control1: p(4, -3), control2: p(40, -3)); $0.addQuadCurve(to: p(28.7, 23), control: p(35, 17)); $0.addQuadCurve(to: p(15.3, 23), control: p(22, 17)); $0.addQuadCurve(to: p(2, 23), control: p(9, 17)) }
        curve(cream, 1.4) { $0.move(to: p(15.3, 22)); $0.addQuadCurve(to: p(22, 4), control: p(15, 10)); $0.addQuadCurve(to: p(28.7, 22), control: p(29, 10)) }
    }
    private func syringe() {
        line(ink, 2, p(22, -8), p(22, 6))
        box(cream, 15.5, 5, 13, 25, 2); box(green, 15.5, 15, 13, 15, 2); frame(ink, 2, 15.5, 5, 13, 25, 2)
        line(ink, 3.4, p(12, 31), p(32, 31))
        flat(steel, 4, p(22, 32), p(22, 42)); line(ink, 4, p(15, 43), p(29, 43))
    }
    private func pan() {
        line(bark, 6, p(22, 27), p(22, 48))
        oval(ink, 22, 11, 17, 17); ring(steel, 1.6, 22, 11, 14, 14)
        // Un huevo frito: sin él parecía una lupa.
        oval(cream, 20, 9, 7.5, 7); oval(cream, 26, 13, 6.5, 6); oval(cream, 19, 15, 5, 4.5)
        oval(Self.hex(0xF0A91C), 22, 11, 4, 4)
    }
    private func spotlight() {
        poly(Self.hex(0xF0A91C), p(12, 25), p(32, 25), p(42, 43), p(2, 43))
        flat(ink, 3, p(8, 2), p(36, 2)); line(steel, 3, p(22, 2), p(22, 8))
        shape(ink) { $0.move(to: p(15, 6)); $0.addLine(to: p(29, 6)); $0.addLine(to: p(33, 24)); $0.addLine(to: p(11, 24)) }
        line(steel, 3, p(9, 24.5), p(35, 24.5))
        flat(shine, 1.6, p(17, 12), p(27, 12)); flat(shine, 1.6, p(16, 16.5), p(28, 16.5))
    }
    private func anchor() {
        ring(blue, 3.4, 22, 6, 4, 4)
        line(blue, 4.4, p(22, 11), p(22, 38)); line(blue, 4.2, p(13, 16), p(31, 16))
        curve(blue, 4.8) { $0.move(to: p(6, 28)); $0.addQuadCurve(to: p(22, 40), control: p(8, 39)); $0.addQuadCurve(to: p(38, 28), control: p(36, 39)) }
        poly(blue, p(5, 20), p(12, 30), p(1, 31)); poly(blue, p(39, 20), p(43, 31), p(32, 30))
    }
}
#endif
