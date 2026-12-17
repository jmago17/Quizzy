#if os(iOS) || os(watchOS)
//
//  KuizzyPass.swift — «Kuizzy completo»: un pago único que lo desbloquea todo. Desde 2026-11-30.
//  Compartido por iPhone y reloj (la compra es del mismo registro de app, así que vale en los dos).
//
//  Gratis (decisión de Josu, 2026-11-30):
//   - el diario de cada juego, salvo los dos misterios: Elemental y Sabueso se alternan (un día cada uno);
//   - un arcade al día (rota; en el iPhone, desde 2026-12-06, Escuadrón y Marcianitos se turnan).
//  De pago: los dos misterios cada día, «Jugar otro» / «Generar otro», Decoder Infinito y todos los arcades.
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

    /// El misterio gratis del día: Elemental los días pares, Sabueso los impares.
    static func freeMystery(day: Int) -> PuzzleKind { day.isMultiple(of: 2) ? .murdle : .murdoku }

    /// ¿Está con candado hoy este diario?
    static func isLocked(_ kind: PuzzleKind, day: Int, unlocked: Bool) -> Bool {
        guard !unlocked, kind == .murdle || kind == .murdoku else { return false }
        return kind != freeMystery(day: day)
    }

    /// Los diarios que cuentan hoy (contador «x de n», racha, «Siguiente»).
    static func todays(_ offered: [PuzzleKind], day: Int, unlocked: Bool) -> [PuzzleKind] {
        offered.filter { !isLocked($0, day: day, unlocked: unlocked) }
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
    private static func entitlement() async -> Bool? {
        var uncertain = false
        for await result in Transaction.currentEntitlements {
            switch result {
            case .verified(let transaction) where transaction.productID == FreeTier.productID:
                return transaction.revocationDate == nil
            case .unverified(let transaction, _) where transaction.productID == FreeTier.productID:
                uncertain = true
            default: continue
            }
        }
        return uncertain || Task.isCancelled ? nil : false
    }

    private var revision = 0

    func refresh() async {
        revision += 1
        let version = revision
        guard let owned = await Self.entitlement(), revision == version, !Task.isCancelled else { return }
        set(owned)
    }

    func purchase() async {
        guard !busy else { return }
        busy = true
        defer { busy = false }
        await loadProduct()
        guard let product else {
            message = AppLanguage.text("La tienda no responde. Prueba más tarde.", "The store is not responding. Try again later.")
            return
        }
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
        await restore(sync: { try await AppStore.sync() }, read: { await Self.entitlement() })
    }

    func restore(sync: () async throws -> Void, read: () async -> Bool?) async {
        guard !busy else { return }
        busy = true
        message = nil
        revision += 1
        defer { busy = false }
        do {
            try await sync()
            try Task.checkCancellation()
            let version = revision
            let owned = await read()
            guard !Task.isCancelled, version == revision else { return }
            guard let owned else {
                message = AppLanguage.text("No se pudo verificar la compra.", "The purchase could not be verified.")
                return
            }
            set(owned)
            if !owned {
                message = AppLanguage.text("No hay ninguna compra que restaurar con esta cuenta.", "There is no purchase to restore on this account.")
            }
        } catch is CancellationError {
            return
        } catch StoreKitError.userCancelled {
            return
        } catch {
            message = AppLanguage.text("No se pudieron restaurar las compras. Inténtalo más tarde.", "Could not restore purchases. Try again later.")
        }
    }

    private func set(_ owned: Bool) {
        revision += 1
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
         ("magnifyingglass", AppLanguage.text("Elemental y Sabueso todos los días", "Elemental and Sleuth every day")),
         ("infinity", AppLanguage.text("Decoder Infinito", "Decoder Infinite")),
         ("gamecontroller", AppLanguage.text("Todos los arcades del reloj, cuando quieras", "Every watch arcade, any time"))]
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
