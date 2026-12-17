@MainActor private final class PhoneHost {
    var loadedKey: DailyKey?
    var cachedGames: [DailyKey: [PuzzleKind: String]] = [:]
    var preparingKind: PuzzleKind?
    var generating = Set<PuzzleKind>()
    var generationToken = UUID()
    var generated: [PuzzleKind: String] = [:]
    var route: String?
    // PREPARE_LIST

    func resume(_ key: DailyKey) {
        prepareList(for: key)
        if generated[.anygram] == nil { generated[.anygram] = "day-\(key.day)-\(key.language.rawValue)" }
    }
}

@MainActor private final class WatchHost {
    typealias WatchPuzzle = String
    struct WatchPuzzleBox: Sendable {
        let value: String?
        init(_ value: String?) { self.value = value }
    }
    var clock = DailyKey()
    var loadedKey: DailyKey?
    var jobs: [PuzzleKind: Task<Void, Never>] = [:]
    var preparing = Set<PuzzleKind>()
    var puzzles: [PuzzleKind: String] = [:]
    func refreshIfNeeded() { resetJobs(for: clock) }
    // RESET_JOBS
    // GENERATE

    func start(_ make: @escaping @Sendable () -> String?) -> Task<Void, Never> {
        refreshIfNeeded()
        generate(.anygram, make)
        return jobs[.anygram]!
    }
}

@MainActor func maintenanceChecks() async {
    let midnight = Calendar(identifier: .gregorian).startOfDay(for: .now)
    let before = DailyKey(date: midnight.addingTimeInterval(-1), language: .spanish)
    let after = DailyKey(date: midnight, language: .spanish)
    let english = DailyKey(date: midnight, language: .english)
    let phone = PhoneHost()
    phone.resume(before)
    phone.route = phone.generated[.anygram]
    let open = phone.route!
    phone.resume(after)
    precondition(phone.route == open && phone.generated[.anygram] != open)
    phone.generated[.anygram] = "another"
    phone.resume(after)
    precondition(phone.generated[.anygram] == "another")
    phone.resume(english)
    precondition(phone.generated[.anygram]!.hasSuffix("-en") && phone.route == open)

    phone.resume(after)
    precondition(phone.generated[.anygram] == "another")
    for (old, new) in [(before, after), (after, english)] {
        let watch = WatchHost()
        let gate = DispatchSemaphore(value: 0)
        watch.clock = old
        let first = watch.start { gate.wait(); return "old" }
        watch.clock = new
        await watch.start { "new" }.value
        gate.signal()
        await first.value
        precondition(watch.puzzles[.anygram] == "new" && watch.preparing.isEmpty)
    }

    let delayed = WatchHost()
    delayed.clock = before
    let stale = delayed.start { "expired" }
    delayed.clock = after
    await stale.value
    precondition(delayed.loadedKey == after && delayed.puzzles.isEmpty)

    AppLanguage.setSelection("es", in: testDefaults)
    let progress = PuzzleProgress.shared
    // v1 wire format, written independently of the current encoder.
    let old = Data(#"{"anygram":{"_0":{"id":"any-1","letters":"SOL","answers":["SOL"],"boardRows":1,"boardCols":3,"entries":[{"word":"SOL","row":0,"col":0,"direction":{"horizontal":{}}}]}}}"#.utf8)
    testDefaults.set(["100|es|anygram":old], forKey:"newsraider.puzzleSnapshots.v1")
    testDefaults.set(["any-1":["found":["SOL"],"elapsed":37,"fill":["0,0":"S"]]], forKey:"newsraider.puzzles")
    let candidate = AnygramDefault.puzzle!
    DispatchQueue.concurrentPerform(iterations: 24) { i in
        PuzzleSnapshotStore.save(.anygram(candidate), kind: .anygram, language: .spanish, day: 100+i, defaults: testDefaults)
    }
    for day in 100...123 {
        guard case .anygram(let grid)? = PuzzleSnapshotStore.load(kind: .anygram, language: .spanish, day: day, defaults: testDefaults)
        else { preconditionFailure("Lost snapshot") }
        if day == 100 {
            precondition(grid.id == "any-1" && progress.found(grid.id) == ["SOL"])
            precondition(progress.elapsed(grid.id) == 37 && progress.fill(grid.id)["0,0"] == "S")
        }
    }
    PuzzleSnapshotStore.save(.anygram(candidate), kind: .anygram, language: .spanish, day: 131, defaults: testDefaults)
    precondition(PuzzleSnapshotStore.load(kind: .anygram, language: .spanish, day: 100, defaults: testDefaults) == nil)
    precondition(PuzzleSnapshotStore.load(kind: .anygram, language: .spanish, day: 101, defaults: testDefaults) != nil)
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier: "en_US_POSIX")
    fmt.dateFormat = "yyyy-MM-dd"
    for (offsets, expected) in [([1,2],2), ([0,1,2],3), ([2,3],0), ([0,2],1)] {
        let days = offsets.map { fmt.string(from: Calendar.current.date(byAdding: .day, value: -$0, to: midnight)!) }
        testDefaults.set(days, forKey:"newsraider.puzzleFullDays")
        precondition(progress.streak == expected)
    }
    testDefaults.set(["crossword":[7.0,41], "completed:minicross-d1":[41], "completed:en-minicross-d2":[8]],
                     forKey:"newsraider.puzzleTimings")
    precondition(progress.best(.minicross) == 41)
    progress.recordTime(33, kind:.minicross, puzzleID:"minicross-d3")
    precondition(progress.best(.minicross) == 33 && progress.best(.crossword) == 7)
    await restoreChecks()
    await queueChecks()
    if ProcessInfo.processInfo.environment["QUIZZY_BENCH_HISTORY"] == "1" { benchmarkHistory() }
    print("PASS rollover, late Watch tasks, v1 progress, concurrent snapshots, streak, crossword, restore and score retries")
}

@MainActor private func restoreChecks() async {
    let pass = KuizzyPass.shared
    await pass.restore(sync: {}, read: { true })
    await pass.restore(sync: { throw URLError(.notConnectedToInternet) }, read: { preconditionFailure() })
    precondition(pass.unlocked && pass.message?.contains("Inténtalo") == true)
    await pass.restore(sync: { throw StoreKitError.userCancelled }, read: { preconditionFailure() })
    precondition(pass.unlocked && pass.message == nil)
    await pass.restore(sync: {
        await pass.restore(sync: { preconditionFailure() }, read: { false })
    }, read: { nil })
    precondition(pass.unlocked && pass.message != nil)
    await pass.restore(sync: {}, read: { false })
    precondition(!pass.unlocked && !pass.busy && pass.message?.contains("ninguna compra") == true)
}

@MainActor private func queueChecks() async {
    let board = GameCenterBoards.daily(.minicross, language: .spanish)!
    let now = Date(timeIntervalSince1970: 6*3600-1)
    var queue = ScoreQueue(defaults:testDefaults)
    queue.enqueue(33, board:board, player:"A", now:now)
    var sent = [Int]()
    await queue.flush(player:{"A"}, now:{now}) { _ in throw URLError(.notConnectedToInternet) }
    queue = ScoreQueue(defaults:testDefaults)
    await queue.flush(player:{"B"}, now:{now}) { _ in preconditionFailure() }
    await queue.flush(player:{"A"}, now:{now.addingTimeInterval(1)}) { _ in preconditionFailure() }
    await queue.flush(player:{"A"}, now:{now}) { sent.append($0.score) }
    queue.enqueue(33, board:board, player:"A", now:now)
    await queue.flush(player:{"A"}, now:{now}) { _ in preconditionFailure() }
    let arcade = GameCenterBoards.arcade("jump")
    queue.enqueue(5, board:arcade, player:"A", now:now)
    await queue.flush(player:{"A"}, now:{now}) { entry in
        sent.append(entry.score)
        queue.enqueue(10, board:arcade, player:"A", now:now)
    }
    await queue.flush(player:{"A"}, now:{now.addingTimeInterval(86400)}) { sent.append($0.score) }
    precondition(sent == [33,5,10])
    let next = now.addingTimeInterval(1)
    queue.enqueue(45, board: board, player: "A", now: next)
    queue.enqueue(47, board: board, player: "A", now: next)
    await queue.flush(player: { "A" }, now: { next }) { entry in
        sent.append(entry.score)
        await queue.flush(player: { "A" }, now: { next }) { _ in preconditionFailure() }
    }
    precondition(sent == [33,5,10,45])
}

/// Optional local measurement. Run last because it replaces the isolated history.
@MainActor private func benchmarkHistory() {
    for count in [100, 1000, 3000] {
        var rows: [String: Any] = [:]
        for i in 0..<count {
            var row: [String: Any] = ["done": true, "elapsed": 120 + i]
            if i % 4 == 0 {
                row["fill"] = Dictionary(uniqueKeysWithValues: (0..<25).map { ("\($0),0", "A") })
            } else if i % 4 == 1 {
                row["found"] = ["CASA", "AIRE", "PIEDRA", "COSA", "LETRA"]
            }
            rows["minicross-d\(i)"] = row
        }
        testDefaults.set(rows, forKey: "newsraider.puzzles")
        var times: [Double] = []
        for i in 0...25 {
            let start = ProcessInfo.processInfo.systemUptime
            PuzzleProgress.shared.setElapsed("current", i)
            if i > 0 { times.append((ProcessInfo.processInfo.systemUptime - start) * 1000) }
        }
        times.sort()
        print("setElapsed \(count) rows, ms median \(times[12]), p95 \(times[23])")
    }
}
