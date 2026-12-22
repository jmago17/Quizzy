#if os(iOS)
//
//  MurdokuCast.swift — Kuizzy
//  El reparto de Sabueso (2026-12-22): 20 personajes fijos, cada uno con su animal, nombre y
//  oficio. En cada caso salen cinco. Solo datos; los dibujos están en `MurdokuPortraits.swift`.
//

import Foundation

struct MurdokuCharacter: Sendable, Hashable {
    let name: String
    /// Oficio que sugiere el disfraz. Solo ambientación; no es una pista. Siempre palabras que
    /// valen para cualquier género.
    let role: (es: String, en: String)

    static func == (a: Self, b: Self) -> Bool { a.name == b.name }
    func hash(into hasher: inout Hasher) { hasher.combine(name) }

    /// La posición es el dibujo. Añadir al final; reordenar cambia quién sale en cada caso.
    static let all: [MurdokuCharacter] = [
        .init(name: "Bruno", role: ("detective", "detective")),          // zorro
        .init(name: "Irene", role: ("archivista", "archivist")),         // oso con gafas
        .init(name: "Elena", role: ("socorrista", "medic")),             // conejo
        .init(name: "Félix", role: ("agente", "constable")),             // tejón
        .init(name: "Carmen", role: ("pianista", "pianist")),            // gato
        .init(name: "León", role: ("cantante", "singer")),               // león
        .init(name: "Adriana", role: ("artista", "artist")),             // panda
        .init(name: "Diego", role: ("periodista", "reporter")),          // mapache
        .init(name: "Mateo", role: ("atleta", "athlete")),               // rana
        .init(name: "Nora", role: ("chef", "chef")),                     // cerdo
        .init(name: "Vega", role: ("piloto", "pilot")),                  // pingüino
        .init(name: "Nadia", role: ("electricista", "electrician")),     // ratón
        .init(name: "Hugo", role: ("taxista", "taxi driver")),           // perro
        .init(name: "Mara", role: ("florista", "florist")),              // ciervo
        .init(name: "Elías", role: ("novelista", "novelist")),           // elefante
        .init(name: "Lucía", role: ("ajedrecista", "chess player")),     // koala
        .init(name: "Orión", role: ("astronauta", "astronaut")),         // mono
        .init(name: "Julia", role: ("malabarista", "juggler")),          // tigre
        .init(name: "Óscar", role: ("comerciante", "merchant")),         // vaca
        .init(name: "Simón", role: ("submarinista", "diver"))            // pato
    ]

    /// Los cinco del caso. Usa su propio azar: el plano, las pistas y la solución de cada semilla
    /// (el diario incluido) no dependen de quién salga.
    static func pick(seed: UInt64, count: Int = 5) -> [Int] {
        var rng = SeededGenerator(seed: seed ^ 0x5245_5041_5254_4F)
        return Array(rng.shuffled(Array(all.indices)).prefix(count))
    }
}

extension MurdokuPuzzle {
    /// El personaje que hace de sospechoso `index` en este caso.
    func character(_ index: Int) -> MurdokuCharacter { MurdokuCharacter.all[cast[index]] }
}
#endif
