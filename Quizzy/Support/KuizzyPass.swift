#if os(iOS) || os(watchOS)
//
//  KuizzyPass.swift — «Kuizzy completo»: un pago único que lo desbloquea todo. Desde 2026-11-30.
//  Compartido por iPhone y reloj (la compra es del mismo registro de app, así que vale en los dos).
//
//  Gratis (decisión de Josu, 2026-11-30):
//   - el diario de cada juego (hasta el 2026-12-22 Elemental y Sabueso se turnaban; retirado Elemental, sin candados);
//   - un arcade al día (rota; en el iPhone, desde 2026-12-06, Escuadrón y Marcianitos se turnan).
//  De pago: «Jugar otro» / «Generar otro», Decoder Infinito y todos los arcades.
//
//  `FreeTier` son reglas puras (con test en `Tests/FreeTier`); `KuizzyPass` habla con StoreKit 2 y guarda el
//  resultado en UserDefaults para que las reglas (y `PuzzleProgress`, fuera del hilo principal) lo lean sin esperar.
//

import Foundation
import StoreKit

enum FreeTier {
    static let productID = "com.maromeapps.quizzies.full"
    static let unlockedKey = "kuizzy.pass.unlocked"

    /// Lo que dijo StoreKit la última vez (o el gancho DEBUG). Lectura síncrona y segura desde cualquier hilo.
    static var unlocked: Bool {
        #if DEBUG
        if let forced = ProcessInfo.processInfo.environment["NR_PASS"] ?? ProcessInfo.processInfo.environment["QW_PASS"] {
            return forced == "1"
        }
        #endif
        return UserDefaults.standard.bool(forKey: unlockedKey)
    }

    /// Índice del arcade gratis de hoy entre `count` (el mismo para todos; rota cada día).
    static func freeArcadeIndex(day: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return ((day % count) + count) % count
    }
}

/// Estado de la compra. Un único objeto por proceso (`shared`); las vistas lo observan.
@MainActor
final class KuizzyPass: ObservableObject {
    static let shared = KuizzyPass()

    @Published private(set) var unlocked = FreeTier.unlocked
    @Published private(set) var product: Product?
    @Published private(set) var busy = false
    @Published var message: String?

    private var updates: Task<Void, Never>?

    private init() {}

    /// Al arrancar la app: escucha compras que llegan solas (otro dispositivo, «Ask to Buy», reembolsos) y
    /// comprueba lo que hay.
    func start() {
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await update in Transaction.updates {
                if case .verified(let t) = update { await t.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh(); await loadProduct() }
    }

    func loadProduct() async {
        guard product == nil else { return }
        product = try? await Product.products(for: [FreeTier.productID]).first
    }

    /// Mira las compras vigentes (sin red si ya están en el dispositivo).
    func refresh() async {
        var owned = false
        for await entitlement in Transaction.currentEntitlements {
            if case .verified(let t) = entitlement, t.productID == FreeTier.productID, t.revocationDate == nil { owned = true }
        }
        set(owned)
    }

    func purchase() async {
        await loadProduct()
        guard let product else {
            message = AppLanguage.text("La tienda no responde. Prueba más tarde.", "The store is not responding. Try again later.")
            return
        }
        busy = true
        defer { busy = false }
        do {
            switch try await product.purchase() {
            case .success(let result):
                if case .verified(let t) = result {
                    await t.finish()
                    set(true)
                } else {
                    message = AppLanguage.text("No se pudo verificar la compra.", "The purchase could not be verified.")
                }
            case .pending:
                message = AppLanguage.text("Compra pendiente de aprobación.", "Purchase waiting for approval.")
            case .userCancelled:
                break
            @unknown default:
                break
            }
        } catch {
            message = AppLanguage.text("No se pudo completar la compra.", "The purchase could not be completed.")
        }
    }

    func restore() async {
        busy = true
        defer { busy = false }
        try? await AppStore.sync()
        await refresh()
        if !unlocked {
            message = AppLanguage.text("No hay ninguna compra que restaurar con esta cuenta.", "There is no purchase to restore on this account.")
        }
    }

    private func set(_ owned: Bool) {
        #if DEBUG
        if ProcessInfo.processInfo.environment["NR_PASS"] != nil || ProcessInfo.processInfo.environment["QW_PASS"] != nil {
            unlocked = FreeTier.unlocked
            return
        }
        #endif
        UserDefaults.standard.set(owned, forKey: FreeTier.unlockedKey)
        unlocked = owned
        // El contador y la racha dependen de esto.
        PuzzleProgress.shared.objectWillChange.send()
    }

    /// Lo que se desbloquea, para la pantalla de venta (iPhone y reloj).
    static var perks: [(symbol: String, text: String)] {
        [("arrow.clockwise", AppLanguage.text("Jugar otro: partidas nuevas sin límite en todos los juegos",
                                              "Play another: unlimited new games in every puzzle")),
         ("magnifyingglass", AppLanguage.text("Sabueso Fácil y Difícil, además del Medio de cada día", "Sleuth Easy and Hard, besides the daily Medium")),
         ("infinity", AppLanguage.text("Decoder Infinito", "Decoder Infinite")),
         ("gamecontroller", AppLanguage.text("Todos los arcades del iPhone y del reloj, cuando quieras", "Every iPhone and watch arcade, any time"))]
    }

    /// Precio de la tienda, o nada si aún no ha respondido (sin producto no se inventa un precio).
    var priceText: String { product?.displayPrice ?? "" }

    var buyTitle: String {
        let price = priceText
        return price.isEmpty ? AppLanguage.text("Desbloquear", "Unlock")
                             : AppLanguage.text("Desbloquear · \(price)", "Unlock · \(price)")
    }
}
#endif
