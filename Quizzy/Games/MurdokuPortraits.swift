#if os(iOS)
//
//  MurdokuPortraits.swift — Kuizzy
//  Retratos 5–19 del reparto (los cinco primeros siguen en `MurdokuCharacterPortrait`).
//  Mismo lienzo de 44×44 y mismas proporciones: cabeza de 28×27, hocico claro, ropa abajo.
//  Cada animal se distingue por la SILUETA (orejas, melena, cuernos…), no solo por el color:
//  en las notas del tablero se ven a unos 13 puntos.
//

import SwiftUI

struct MurdokuCastPortrait: View {
    let index: Int

    private func c(_ hex: String) -> Color { Color(light: hex, dark: hex) }
    private var dark: Color { c("302923") }
    private var red: Color { c("A94F39") }
    private var cream: Color { c("F2E2D3") }

    var body: some View {
        switch index {
        case 5: lion
        case 6: panda
        case 7: raccoon
        case 8: frog
        case 9: pig
        case 10: penguin
        case 11: mouse
        case 12: dog
        case 13: deer
        case 14: elephant
        case 15: koala
        case 16: monkey
        case 17: tiger
        case 18: cow
        default: duck
        }
    }

    // MARK: Piezas

    private func dot(_ color: Color, _ w: CGFloat, _ h: CGFloat, _ x: CGFloat, _ y: CGFloat, turn: Double = 0) -> some View {
        Ellipse().fill(color).frame(width: w, height: h).rotationEffect(.degrees(turn)).offset(x: x, y: y)
    }
    private func bar(_ color: Color, _ w: CGFloat, _ h: CGFloat, _ x: CGFloat, _ y: CGFloat, turn: Double = 0) -> some View {
        Capsule().fill(color).frame(width: w, height: h).rotationEffect(.degrees(turn)).offset(x: x, y: y)
    }
    private func box(_ color: Color, _ w: CGFloat, _ h: CGFloat, _ x: CGFloat, _ y: CGFloat, radius: CGFloat = 2) -> some View {
        RoundedRectangle(cornerRadius: radius).fill(color).frame(width: w, height: h).offset(x: x, y: y)
    }
    /// La misma pieza a los dos lados de la cara.
    private func pair<V: View>(@ViewBuilder _ piece: (_ side: CGFloat) -> V) -> some View {
        ZStack { piece(-1); piece(1) }
    }
    private func clothes(_ hex: String) -> some View { box(c(hex), 34, 22, 0, 19, radius: 12) }
    private func head(_ color: Color, w: CGFloat = 28) -> some View { dot(color, w, 27, 0, -2) }
    private func muzzle(_ color: Color, _ w: CGFloat = 17, _ h: CGFloat = 10) -> some View { dot(color, w, h, 0, 5) }
    private func eyes(y: CGFloat = -3, gap: CGFloat = 5.4) -> some View { pair { dot(dark, 2.8, 2.8, $0 * gap, y) } }
    private func nose(_ color: Color, _ w: CGFloat = 4, _ h: CGFloat = 3) -> some View { dot(color, w, h, 0, 3) }

    // MARK: Animales

    private var lion: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in   // melena
                Circle().fill(c("8E4F26")).frame(width: 12, height: 12).offset(y: -15).rotationEffect(.degrees(Double(i) * 30))
            }.offset(y: -1)
            clothes("5B3A63")
            head(c("E3AE5B"), w: 26)
            muzzle(cream); eyes(); nose(dark, 5, 3.5)
            bar(c("E9C766"), 11, 3, 0, 15); dot(c("E9C766"), 4.5, 4.5, 0, 17)   // collar
        }
    }

    private var panda: some View {
        ZStack {
            pair { dot(c("2F2D33"), 12, 12, $0 * 11, -12) }
            clothes("3F6E78")
            head(c("F7F3EA"))
            pair { dot(c("2F2D33"), 8, 9.5, $0 * 6, -2.5, turn: Double($0) * -28) }
            pair { dot(c("F7F3EA"), 2.8, 2.8, $0 * 5.6, -3) }
            nose(dark, 5, 3.5)
            dot(red, 23, 8, -2, -14, turn: -8); bar(red, 2, 4, -2, -19)   // boina
        }
    }

    private var raccoon: some View {
        ZStack {
            pair { MurdokuCastEar().fill(c("5F6468")).frame(width: 11, height: 12).offset(x: $0 * 10, y: -13) }
            clothes("7A5C3C")
            head(c("A7ABAA"))
            bar(c("3B3E44"), 26, 9, 0, -2.5)   // antifaz
            muzzle(c("F1EEE6"), 15, 11)
            pair { dot(.white, 4.4, 4.4, $0 * 5.4, -3) }
            eyes(); nose(dark, 4.5, 3)
            box(c("6B4F35"), 20, 6, 0, -15, radius: 2.5); bar(c("6B4F35"), 28, 3.5, 0, -12)   // sombrero con pase
            box(cream, 5, 5, 6, -16, radius: 0.5)
        }
    }

    private var frog: some View {
        ZStack {
            clothes("D08A3E")
            pair { dot(c("6FA354"), 11, 11, $0 * 8, -13) }
            dot(c("6FA354"), 32, 24, 0, -1)
            dot(c("CFE0A6"), 24, 9, 0, 6)
            pair { dot(.white, 7, 7, $0 * 8, -14) }
            pair { dot(dark, 3.4, 3.4, $0 * 8, -14) }
            bar(dark, 13, 1.3, 0, 4)
            bar(.white, 30, 4, 0, -6); bar(red, 30, 1.4, 0, -6)   // cinta
        }
    }

    private var pig: some View {
        ZStack {
            pair { MurdokuCastEar().fill(c("D98C8C")).frame(width: 10, height: 11).rotationEffect(.degrees(Double($0) * 28)).offset(x: $0 * 11, y: -10) }
            clothes("F4F1EA")
            head(c("EDB0A8"))
            dot(c("D98C8C"), 13, 9, 0, 4)
            pair { dot(c("8C4A4A"), 2.2, 3.4, $0 * 2.6, 4) }
            eyes()
            pair { dot(.white, 9, 9, $0 * 6, -18) }; dot(.white, 10, 10, 0, -19)   // gorro de cocina
            box(c("E4DFD3"), 18, 5, 0, -13, radius: 1.5)
            pair { dot(dark, 1.8, 1.8, $0 * 3, 15) }
        }
    }

    private var penguin: some View {
        ZStack {
            clothes("7B4B2E")
            dot(c("2E3A4B"), 30, 31, 0, -3)
            pair { dot(c("F7F3EA"), 13, 17, $0 * 5, 1) }
            eyes(y: -1)
            MurdokuCastEar().fill(c("E89A3C")).frame(width: 8, height: 7).rotationEffect(.degrees(180)).offset(y: 5)
            bar(c("5B3A25"), 30, 3.5, 0, -11)   // gafas de vuelo
            pair { dot(c("C99A4B"), 11, 9, $0 * 6, -11) }
            pair { dot(c("A9D3E2"), 7.5, 6, $0 * 6, -11) }
        }
    }

    private var mouse: some View {
        ZStack {
            pair { dot(c("B59E8C"), 17, 17, $0 * 13, -9) }
            pair { dot(c("E7B7AC"), 10.5, 10.5, $0 * 13, -9) }
            clothes("3F6183")
            head(c("B59E8C"), w: 25)
            muzzle(cream, 13, 9); eyes(); nose(c("C9685F"), 4, 3.4)
            pair { bar(dark.opacity(0.6), 7, 0.8, $0 * 10, 5, turn: Double($0) * -8) }
            MurdokuCastDome().fill(c("EDB934")).frame(width: 23, height: 10).offset(y: -14)   // casco
            bar(c("CF9A1F"), 27, 3, 0, -9)
        }
    }

    private var dog: some View {
        ZStack {
            clothes("E0B23C")
            head(c("D9B27C"))
            pair { dot(c("7A4E30"), 10, 21, $0 * 14, 0, turn: Double($0) * -10) }
            muzzle(cream, 17, 12); eyes(); nose(dark, 6, 4)
            dot(c("D86B6B"), 4, 5, 0, 9)
            dot(c("4A5560"), 26, 10, 0, -13); bar(c("333C45"), 18, 4, 0, -9.5)   // gorra
        }
    }

    private var deer: some View {
        ZStack {
            pair { side in   // cuernos
                bar(c("6E4B32"), 2.6, 13, side * 7, -16, turn: Double(side) * 18)
                bar(c("6E4B32"), 2.4, 7, side * 11, -16, turn: Double(side) * 62)
            }
            pair { dot(c("A9714A"), 12, 7, $0 * 15, -7, turn: Double($0) * -18) }
            clothes("5F8061")
            head(c("B97F54"), w: 25)
            muzzle(cream, 14, 11); eyes(); nose(dark, 5, 3.6)
            ForEach(0..<5, id: \.self) { i in   // flor
                Circle().fill(c("F3C6D0")).frame(width: 4.4, height: 4.4).offset(y: -3.2).rotationEffect(.degrees(Double(i) * 72))
            }.offset(x: 9, y: -11)
            dot(c("E9B93E"), 3.4, 3.4, 9, -11)
        }
    }

    private var elephant: some View {
        ZStack {
            pair { dot(c("76839B"), 18, 24, $0 * 14, -2) }
            pair { dot(c("C9AEBB"), 10, 16, $0 * 14, -2) }
            clothes("7A3F45")
            head(c("8C99B0"), w: 25)
            box(c("8C99B0"), 8, 19, 0, 9, radius: 4)   // trompa
            ForEach(0..<3, id: \.self) { i in bar(c("6B7890"), 6, 1, 0, 7 + CGFloat(i) * 3.5) }
            eyes(y: -4, gap: 6)
            Circle().stroke(c("E0BE62"), lineWidth: 1.4).frame(width: 8.5, height: 8.5).offset(x: 6, y: -4)   // monóculo
            pair { bar(c("F7F3EA"), 2.6, 6, $0 * 7, 8, turn: Double($0) * -20) }
        }
    }

    private var koala: some View {
        ZStack {
            pair { side in
                dot(c("8E959B"), 16, 16, side * 13, -10)
                dot(c("8E959B"), 7, 7, side * 19, -4)
                dot(c("F1EEE8"), 9, 9, side * 13, -9)
            }
            clothes("2F2D33")
            head(c("A3AAB0"))
            box(c("37383D"), 7, 11, 0, 2, radius: 3.5)
            eyes(gap: 7)
            box(c("F4F1EA"), 6, 9, 0, 17, radius: 1)   // peón en la pechera
            dot(dark, 3, 3, 0, 15); box(dark, 4, 1.6, 0, 19, radius: 0.5); bar(dark, 1.6, 4, 0, 17)
        }
    }

    private var monkey: some View {
        ZStack {
            clothes("E6E9EC")
            Circle().fill(c("DCE8EF")).frame(width: 41, height: 41).offset(y: -2)   // escafandra
            Circle().stroke(c("9AA7B2"), lineWidth: 2.4).frame(width: 40, height: 40).offset(y: -2)
            pair { dot(c("6B4430"), 10, 10, $0 * 13, -2) }
            pair { dot(c("E5BC97"), 5.5, 5.5, $0 * 13, -2) }
            dot(c("6B4430"), 26, 26, 0, -3)
            pair { dot(c("E5BC97"), 11, 12, $0 * 4.5, -3) }
            dot(c("E5BC97"), 18, 11, 0, 5)
            eyes(gap: 4.6); nose(c("6B4430"), 4, 2)
            bar(dark, 7, 1.2, 0, 7)
            box(red, 6, 3, 9, 19, radius: 0.5)
        }
    }

    private var tiger: some View {
        ZStack {
            pair { dot(c("DB8436"), 11, 11, $0 * 10, -12) }
            pair { dot(cream, 5, 5, $0 * 10, -12) }
            clothes("35756B")
            head(c("E8943F"))
            bar(dark, 2.2, 7, 0, -11)
            pair { bar(dark, 2, 5.5, $0 * 4.5, -11, turn: Double($0) * 14) }
            pair { bar(dark, 6, 2, $0 * 11, -1, turn: Double($0) * 14) }
            pair { bar(dark, 5.5, 2, $0 * 10.5, 3.5, turn: Double($0) * -8) }
            muzzle(cream, 16, 10); eyes(); nose(c("C9685F"), 5, 3.2)
            dot(red, 6, 6, -7, 16); dot(c("E9C766"), 6, 6, 0, 18); dot(c("8DB7F5"), 6, 6, 7, 16)   // bolas
        }
    }

    private var cow: some View {
        ZStack {
            pair { bar(c("E8DCBD"), 4.5, 12, $0 * 10, -15, turn: Double($0) * 24) }
            pair { dot(c("4A3A33"), 12, 7, $0 * 16, -7, turn: Double($0) * 14) }
            clothes("3E4A66")
            head(c("F5F0E6"))
            dot(c("4A3A33"), 11, 13, -7, -6, turn: 18)
            dot(c("E6A9A0"), 21, 11, 0, 6)
            pair { dot(c("8C4A4A"), 2.4, 3, $0 * 4, 6) }
            dot(.white, 2.8, 2.8, -5.4, -3); dot(dark, 2.8, 2.8, 5.4, -3)
            bar(c("C9A13B"), 3, 9, 0, 17); pair { bar(red, 7, 4, $0 * 4, 14.5, turn: Double($0) * 18) }   // pajarita
        }
    }

    private var duck: some View {
        ZStack {
            bar(c("E9C23F"), 3, 8, -2, -17, turn: -22); bar(c("E9C23F"), 3, 8, 2, -17, turn: 22)
            clothes("2F3B4C")
            dot(c("F2D04E"), 29, 28, 0, -2)
            dot(c("E58A2E"), 18, 8, 0, 6); bar(c("B9661B"), 14, 1.1, 0, 6)
            box(c("2F6F86"), 25, 11, 0, -4, radius: 5)   // gafas de buceo
            box(c("BFE3EC"), 21, 7.5, 0, -4, radius: 3.5)
            eyes(y: -4)
            bar(red, 3, 22, 17, -8)   // tubo
        }
    }
}

private struct MurdokuCastEar: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.18))
            path.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.maxY), control: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.18))
            path.closeSubpath()
        }
    }
}

private struct MurdokuCastDome: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                          control1: CGPoint(x: rect.minX, y: rect.minY - rect.height * 0.33),
                          control2: CGPoint(x: rect.maxX, y: rect.minY - rect.height * 0.33))
            path.closeSubpath()
        }
    }
}
#endif
