#if os(iOS)
import Combine
import UIKit

extension NSUbiquitousKeyValueStore: CloudStore {
    var allKeys: [String] { Array(dictionaryRepresentation.keys) }
    func put(_ data: Data?, forKey key: String) {
        if let data { set(data, forKey: key) } else { removeObject(forKey: key) }
    }
}

/// Cuándo se sincroniza (`CloudMerger` dice cómo): al abrir, al volver, al salir, cuando llega algo de otro aparato y
/// dos segundos después de jugar.
@MainActor
final class CloudSync {
    static let shared = CloudSync()
    /// Diarios cambiados por otro aparato: la portada los recarga y, si hay uno abierto, lo vuelve a abrir.
    let changes = PassthroughSubject<[CloudMerger.Change], Never>()
    /// Lo pone la portada: Decoder está en pantalla.
    var decoderOpen = false

    private let store = NSUbiquitousKeyValueStore.default
    private var watchers = Set<AnyCancellable>()
    private lazy var merger = CloudMerger(progress: .shared, cloud: store,
                                          device: String((UIDevice.current.identifierForVendor?.uuidString ?? "x").prefix(8)))

    func start() {
        guard watchers.isEmpty else { return }
        let center = NotificationCenter.default
        center.publisher(for: NSUbiquitousKeyValueStore.didChangeExternallyNotification).receive(on: DispatchQueue.main)
            .sink { [weak self] note in
                if note.userInfo?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int == NSUbiquitousKeyValueStoreAccountChange { self?.merger.forgetBase() }
                self?.sync()
            }.store(in: &watchers)
        center.publisher(for: UIApplication.didBecomeActiveNotification)
            .sink { [weak self] _ in self?.store.synchronize(); self?.sync() }.store(in: &watchers)
        center.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.sync(); self?.store.synchronize() }.store(in: &watchers)
        PuzzleProgress.shared.objectWillChange.debounce(for: .seconds(2), scheduler: DispatchQueue.main)
            .sink { [weak self] in self?.sync() }.store(in: &watchers)
        store.synchronize()
        sync()
        #if DEBUG
        // NR_CLOUD_TEST=1: a los 25 s, «otro aparato» ha puesto dos intentos en el Palabro de hoy.
        if ProcessInfo.processInfo.environment["NR_CLOUD_TEST"] == "1" {
            Task {
                try? await Task.sleep(for: .seconds(25))
                let key = merger.dailyKey(.wordle)
                var record = CloudRecord(body: ["id": PuzzleProgress.shared.todaysPuzzleID(.wordle) ?? "", "entry": ["found": ["CASAS", "PERRO"], "elapsed": 99]])
                record.versions = (CloudRecord(store.data(forKey: key))?.versions ?? [:]).merging(["otro": 1], uniquingKeysWith: +)
                store.put(record.data, forKey: key)
                sync()
            }
        }
        #endif
    }

    func sync() {
        let changed = merger.sync(decoderOpen: decoderOpen)
        if !changed.isEmpty { changes.send(changed) }
    }

    func wipe() { merger.wipe() }
}
#endif
