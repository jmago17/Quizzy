#if os(iOS)
//
//  MurdokuItems.swift — Kuizzy
//  Objetos de Sabueso en Medio y Difícil (2026-12-22): 24, de los que salen cinco por caso.
//  Solo datos; cada uno tiene su dibujo en `MurdokuItemArt.swift`. El Fácil (y el diario) no lleva.
//

import Foundation

extension MurdokuPuzzle {
    struct Item: Sendable, Hashable {
        enum Kind: String, CaseIterable, Sendable, Hashable {
            case knife, dagger, letterOpener, scissors, pistol, crossbow, rope, cable, belt, poison, goblet, vase
            case candelabra, statuette, hammer, wrench, axe, shovel, cane, umbrella, syringe, pan, spotlight, anchor
        }
        /// Objetos que de lejos se parecen: nunca dos de la misma familia en un caso.
        enum Family: Sendable { case blade, loop, vessel, head, pole, other }

        let kind: Kind
        /// Una palabra, para la ficha. No se repite.
        let shortName: String
        /// Con artículo: «el hacha», «las tijeras».
        let phrase: String
        let family: Family
        /// Ambientaciones (`Theme.id`) donde no pinta nada.
        let notIn: Set<String>

        var name: String { phrase.split(separator: " ").dropFirst().joined(separator: " ").capitalizedFirst }
        static func == (a: Self, b: Self) -> Bool { a.kind == b.kind }
        func hash(into hasher: inout Hasher) { hasher.combine(kind) }

        init(_ kind: Kind, _ shortName: String, _ phrase: String, _ family: Family = .other, notIn: Set<String> = []) {
            self.kind = kind; self.shortName = shortName; self.phrase = phrase; self.family = family; self.notIn = notIn
        }

        static let all: [Item] = [
            .init(.knife, "Cuchillo", "el cuchillo", .blade),
            .init(.dagger, "Daga", "la daga", .blade, notIn: ["luna"]),
            .init(.letterOpener, "Abrecartas", "el abrecartas", .blade, notIn: ["luna"]),
            .init(.scissors, "Tijeras", "las tijeras"),
            .init(.pistol, "Pistola", "la pistola"),
            .init(.crossbow, "Ballesta", "la ballesta", notIn: ["luna", "orient"]),
            .init(.rope, "Cuerda", "la cuerda", .loop),
            .init(.cable, "Cable", "el cable", .loop),
            .init(.belt, "Cinturón", "el cinturón"),
            .init(.poison, "Veneno", "el veneno", .vessel),
            .init(.goblet, "Copa", "la copa", .vessel, notIn: ["luna"]),
            .init(.vase, "Jarrón", "el jarrón", .vessel, notIn: ["luna"]),
            .init(.candelabra, "Candelabro", "el candelabro", notIn: ["luna"]),
            .init(.statuette, "Estatuilla", "la estatuilla", notIn: ["luna"]),
            .init(.hammer, "Martillo", "el martillo", .head),
            .init(.axe, "Hacha", "el hacha", .head, notIn: ["luna"]),
            .init(.wrench, "Llave", "la llave inglesa", .pole),
            .init(.shovel, "Pala", "la pala", .pole),
            .init(.cane, "Bastón", "el bastón", .pole, notIn: ["luna"]),
            .init(.umbrella, "Paraguas", "el paraguas", notIn: ["luna"]),
            .init(.syringe, "Jeringuilla", "la jeringuilla"),
            .init(.pan, "Sartén", "la sartén"),
            .init(.spotlight, "Foco", "el foco", notIn: ["orient", "nilo", "mansion"]),
            .init(.anchor, "Ancla", "el ancla", notIn: ["luna", "orient", "mansion"])
        ]

        /// Los objetos de un caso: que encajen en la ambientación y que no se confundan entre sí.
        static func pick(theme: String, count: Int, rng: inout SeededGenerator) -> [Item] {
            var families = Set<Family>()
            return Array(rng.shuffled(all.filter { !$0.notIn.contains(theme) })
                .filter { $0.family == .other || families.insert($0.family).inserted }.prefix(count))
        }
    }
}

private extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
#endif
