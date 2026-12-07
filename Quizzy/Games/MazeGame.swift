#if os(iOS)
//
//  MazeGame.swift — News Raider
//  Interactive adaptation of Printables' recursive-backtracker maze.
//

import SwiftUI
import Combine

struct MazeGame: View {
    /// Modos (2026-12-07): «Bola» (laberinto de inclinar con agujeros, `TiltMazeBoard`) y «Camino» (el de siempre,
    /// con mando). Se recuerda el último. Los dos completan el mismo Laberinto del día (`puzzle.id`).
    enum Mode: String { case ball, path }

    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    @AppStorage("maze.mode") private var modeRaw = Mode.ball.rawValue
    let puzzle:MazePuzzle
    @ObservedObject private var progress=PuzzleProgress.shared
    @State private var path:[GridCell]=[]
    @State private var elapsed=0
    @State private var finished=false
    @State private var result: PZResult?
    @State private var tiltLevel: TiltMazeLevel
    @State private var session: TiltSession
    @State private var input = TiltInput()
    @State private var falls = 0

    init(puzzle: MazePuzzle) {
        self.puzzle = puzzle
        let level = TiltMazeLevel.make(mazeID: puzzle.id)
        _tiltLevel = State(initialValue: level)
        _session = State(initialValue: TiltSession(level: level))
    }

    private var mode: Mode {
        #if DEBUG
        if let forced = ProcessInfo.processInfo.environment["NR_MAZE_MODE"].flatMap(Mode.init(rawValue:)) { return forced }
        #endif
        return Mode(rawValue: modeRaw) ?? .ball
    }
    
    private let tick=Timer.publish(every:1,on:.main,in:.common).autoconnect()

    var body:some View {
        GeometryReader { outer in
            let landscape = outer.size.width > outer.size.height * 1.2
            ZStack(alignment: .bottomTrailing) {
                if landscape {
                    HStack(spacing:18) {
                        board.padding(.leading,16).padding(.vertical,8)
                        VStack(alignment:.leading,spacing:20) {
                            modePicker
                            stats
                            Text(mode == .ball ? ballHelp : AppLanguage.text("Usa el mando para moverte hasta la estrella de salida.", "Use the control to reach the exit star.")).font(.headline)
                            Text(mode == .ball ? ballHelp2 : AppLanguage.text("Pulsa la dirección contraria para retroceder.", "Press the opposite direction to go back.")).font(.subheadline).foregroundStyle(.secondary)
                            Spacer()
                        }.padding(.trailing,24).padding(.top,20).frame(width:outer.size.width*0.34)
                    }
                } else {
                    VStack(spacing:12) {
                        modePicker.padding(.horizontal,16)
                        stats.padding(.horizontal,16)
                        board
                        Text(mode == .ball ? ballHelp2 : AppLanguage.text("Usa el mando para moverte hasta la salida", "Use the control to reach the exit")).font(.footnote).foregroundStyle(.secondary)
                            .multilineTextAlignment(.center).padding(.horizontal,16)
                    }.padding(.vertical,12)
                }
                if mode == .path {
                    joystick
                        .padding(.trailing, 22)
                        .padding(.bottom, 22)
                }
            }
        }
        .background(PZGameBackdrop(color: PZ.maze)).navigationTitle(AppLanguage.text("Laberinto", "Maze")).navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if mode == .ball {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(AppLanguage.text("Recalibrar", "Recalibrate"), systemImage: "level") {
                        input.recalibrate()
                        pzHaptic()
                    }
                    .accessibilityHint(AppLanguage.text("Toma la postura actual del dispositivo como plana", "Use the device's current position as level"))
                }
            } else {
            ToolbarItem(placement: .topBarTrailing) {
                Button(AppLanguage.text("Borrar ruta", "Clear path"), systemImage: "arrow.counterclockwise") {
                    path = [GridCell(row: 0, col: puzzle.entranceCol)]
                    // Keep time, hints and completed-day credit: reset is not
                    // a new daily puzzle nor a way to erase hint penalties.
                    finished = false
                    result = nil
                    pzHaptic()
                }
                .accessibilityHint(AppLanguage.text("Vuelve a la entrada del mismo laberinto", "Return to the entrance of this maze"))
            }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button(AppLanguage.text("Reiniciar", "Restart"), systemImage: "arrow.clockwise") {
                    progress.reset(puzzle.id)
                    path = [GridCell(row: 0, col: puzzle.entranceCol)]
                    session.ball = TiltBall(level: tiltLevel)
                    session.hintUntil = -1
                    falls = 0
                    elapsed = 0
                    finished = false
                    result = nil
                    pzHaptic()
                }
                .accessibilityHint(AppLanguage.text("Reinicia tiempo y progreso del mismo laberinto, sin generar otro", "Restart time and progress for this maze without generating another"))
            }
            ToolbarItem(placement: .topBarTrailing) {
                PZHintButton(kind: .maze,
                             isAvailable: !finished,
                             used: progress.hintsUsed(puzzle.id)) { mode == .ball ? ballHint() : revealNextSteps() }
            }
        }
        .onAppear {
            elapsed=progress.elapsed(puzzle.id);finished=progress.isDone(puzzle.id);if path.isEmpty{path=[GridCell(row:0,col:puzzle.entranceCol)]}
            // Ya resuelto: la bola se muestra dentro del agujero dorado.
            if finished { session.ball.pos = tiltLevel.goalCenter; session.ball.state = .won }
            #if DEBUG
            if ProcessInfo.processInfo.environment["NR_DEMO"] == "1" { session.pilot = TiltPilot() }
            #endif
        }
        .onReceive(tick){_ in if !finished{elapsed+=1;if elapsed%5==0{progress.setElapsed(puzzle.id,elapsed)}}}
        .pzRules(.maze)
        .sheet(item: $result) { r in PZResultSheet(result: r) }
    }
    // MARK: Modo bola

    private var modePicker: some View {
        Picker(AppLanguage.text("Modo", "Mode"), selection: Binding(get: { mode }, set: { modeRaw = $0.rawValue; session.last = nil })) {
            Label(AppLanguage.text("Bola", "Ball"), systemImage: "circle.circle.fill").tag(Mode.ball)
            Label(AppLanguage.text("Camino", "Path"), systemImage: "point.topleft.down.to.point.bottomright.curvepath").tag(Mode.path)
        }
        .pickerStyle(.segmented)
    }

    private var stats: some View {
        HStack {
            stat(AppLanguage.text("TIEMPO", "TIME"),PuzzleTiming.clock(TimeInterval(elapsed)))
            Spacer()
            if mode == .ball { stat(AppLanguage.text("CAÍDAS", "FALLS"), "\(falls)") }
            else { stat(AppLanguage.text("SALIDA", "EXIT"),"↓ \(puzzle.exitCol+1)") }
        }
    }

    @ViewBuilder private var board: some View {
        if mode == .ball {
            TiltMazeBoard(level: tiltLevel, active: !finished, session: session, input: input,
                          onFell: { falls = session.ball.falls }) { n in
                falls = n
                complete(metric: (AppLanguage.text("Caídas", "Falls"), "\(n)"),
                         share: AppLanguage.text("bola · \(n) caídas", "ball · \(n) falls"))
            }
        } else {
            mazeBoard
        }
    }

    private var ballHelp: String { AppLanguage.text("Inclina para llevar la bola al agujero dorado.", "Tilt to roll the ball into the golden hole.") }
    private var ballHelp2: String {
        input.available
            ? AppLanguage.text("Si cae en un agujero, vuelve a la última bandera. También puedes arrastrar sobre el tablero.",
                               "Fall in a hole and you go back to the last flag. You can also drag on the board.")
            : AppLanguage.text("Arrastra sobre el tablero para inclinarlo. Si cae en un agujero, vuelve a la última bandera.",
                               "Drag on the board to tilt it. Fall in a hole and you go back to the last flag.")
    }

    private func ballHint() {
        guard !finished else { return }
        progress.addHint(puzzle.id)
        elapsed += PZHintButton.penalty
        progress.setElapsed(puzzle.id, elapsed)
        session.showHint(tiltLevel)
    }

    private var mazeBoard: some View {
        GeometryReader { geo in
            let cell=min(geo.size.width/CGFloat(puzzle.cols),geo.size.height/CGFloat(puzzle.rows))
            Canvas { ctx,_ in draw(ctx:ctx,cell:cell) }
                .frame(width:cell*CGFloat(puzzle.cols),height:cell*CGFloat(puzzle.rows))
                .frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .padding(12)
        // Volumen en el tablero entero (degradado, brillo arriba y una sola sombra),
        // no en cada tramo de pared: el laberinto tiene que seguir leyéndose limpio.
        .background {
            RoundedRectangle(cornerRadius:16)
                .fill(LinearGradient(colors:[PZColor.surface.mix(with:.white,by:0.06),
                                             PZColor.surface.mix(with:.black,by:0.10)],
                                     startPoint:.top,endPoint:.bottom))
                .overlay {
                    RoundedRectangle(cornerRadius:16)
                        .stroke(LinearGradient(colors:[.white.opacity(0.16),.clear],
                                               startPoint:.top,endPoint:.bottom),lineWidth:1)
                }
                .shadow(color:.black.opacity(0.40),radius:10,y:5)
        }
        .padding(.horizontal,16)
    }
    private func stat(_ a:String,_ b:String)->some View{VStack(alignment:.leading){Text(a).font(.caption.bold()).foregroundStyle(.secondary);Text(b).font(.title2.bold()).monospacedDigit()}}

    private var joystick: some View {
        PZJoystick(tint: PZ.maze) { dr, dc in step(dr: dr, dc: dc) }
    }

    /// One discrete grid step, driven by the D-pad. Pressing the opposite
    /// direction of the last move retraces the path instead of being blocked.
    private func step(dr: Int, dc: Int) {
        guard !finished, let last = path.last else { return }
        let next = GridCell(row: last.row + dr, col: last.col + dc)
        guard (0..<puzzle.rows).contains(next.row), (0..<puzzle.cols).contains(next.col) else { return }
        if path.count > 1, next == path[path.count - 2] {
            path.removeLast()
            pzHaptic()
            return
        }
        guard next != last, puzzle.canMove(from: last, to: next) else { return }
        path.append(next)
        pzHaptic()
        if next.row == puzzle.rows - 1 && next.col == puzzle.exitCol { complete() }
    }
    /// Breadth-first route from the current head to the exit. The maze is a
    /// perfect maze, so the first path found is the only one.
    private func routeToExit(from start: GridCell) -> [GridCell] {
        let exit = GridCell(row: puzzle.rows - 1, col: puzzle.exitCol)
        var queue = [start]
        var cameFrom: [GridCell: GridCell] = [:]
        var seen: Set<GridCell> = [start]
        while !queue.isEmpty {
            let cell = queue.removeFirst()
            if cell == exit { break }
            let neighbours = [
                GridCell(row: cell.row - 1, col: cell.col),
                GridCell(row: cell.row + 1, col: cell.col),
                GridCell(row: cell.row, col: cell.col - 1),
                GridCell(row: cell.row, col: cell.col + 1),
            ]
            for n in neighbours where !seen.contains(n) {
                guard (0..<puzzle.rows).contains(n.row),
                      (0..<puzzle.cols).contains(n.col),
                      puzzle.canMove(from: cell, to: n) else { continue }
                seen.insert(n)
                cameFrom[n] = cell
                queue.append(n)
            }
        }
        guard seen.contains(exit) else { return [] }
        var route: [GridCell] = []
        var cursor = exit
        while cursor != start {
            route.append(cursor)
            guard let prev = cameFrom[cursor] else { return [] }
            cursor = prev
        }
        return route.reversed()
    }

    /// Advances the drawn path a few cells along the true route.
    private func revealNextSteps() {
        guard let head = path.last else { return }
        let route = routeToExit(from: head)
        guard !route.isEmpty else { return }
        progress.addHint(puzzle.id)
        elapsed += PZHintButton.penalty
        progress.setElapsed(puzzle.id, elapsed)
        let step = max(3, route.count / 4)
        withAnimation(PZAnim.reveal) {
            path.append(contentsOf: route.prefix(step))
        }
        if let last = path.last, last.row == puzzle.rows - 1, last.col == puzzle.exitCol {
            complete()
        }
    }

    private func complete(metric: (String, String)? = nil, share: String? = nil) {
        finished = true
        // Referencia de la bola: su tablero (7×10 → 90 s), no el de 12×16. La media personal es la de Laberinto
        // (mezcla los dos modos).
        let avg = PuzzleTiming.average(kind: .maze, itemCount: metric != nil ? tiltLevel.rows * tiltLevel.cols : puzzle.rows * puzzle.cols,
                                       boardSize: puzzle.cols)
        progress.setElapsed(puzzle.id, elapsed)
        progress.recordTime(TimeInterval(elapsed), kind: .maze, puzzleID: puzzle.id)
        progress.markDone(puzzle.id)
        progress.noteDayIfComplete()
        PZHaptics.success()
        result = PZResult(
            kind: .maze,
            didWin: true,
            headline: AppLanguage.text("¡Salida encontrada!", "Exit found!"),
            detail: PuzzleTiming.comparison(elapsed: TimeInterval(elapsed),
                                            average: avg.seconds,
                                            personal: avg.personal, kind: .maze),
            metrics: [
                metric ?? (AppLanguage.text("Pasos", "Steps"), "\(path.count)"),
                (AppLanguage.text("Tiempo", "Time"), PuzzleTiming.clock(TimeInterval(elapsed)))
            ],
            shareText: AppLanguage.text("NewsRaider Laberinto · \(share ?? "\(path.count) pasos") · \(PuzzleTiming.clock(TimeInterval(elapsed)))", "NewsRaider Maze · \(share ?? "\(path.count) steps") · \(PuzzleTiming.clock(TimeInterval(elapsed)))"))
    }
    private func draw(ctx:GraphicsContext,cell:CGFloat){
        var walls=Path();for r in 0..<puzzle.rows{for c in 0..<puzzle.cols{let x=CGFloat(c) * cell,y=CGFloat(r) * cell,w=puzzle.walls[r][c];if w&MazePuzzle.north != 0{walls.move(to:.init(x:x,y:y));walls.addLine(to:.init(x:x+cell,y:y))};if w&MazePuzzle.west != 0{walls.move(to:.init(x:x,y:y));walls.addLine(to:.init(x:x,y:y+cell))};if r==puzzle.rows-1,w&MazePuzzle.south != 0{walls.move(to:.init(x:x,y:y+cell));walls.addLine(to:.init(x:x+cell,y:y+cell))};if c==puzzle.cols-1,w&MazePuzzle.east != 0{walls.move(to:.init(x:x+cell,y:y));walls.addLine(to:.init(x:x+cell,y:y+cell))}}};ctx.stroke(walls,with:.color(.primary),lineWidth:2)
        if path.count>1{var p=Path();for(i,x) in path.enumerated(){let q=CGPoint(x:(CGFloat(x.col)+0.5) * cell,y:(CGFloat(x.row)+0.5) * cell);i==0 ? p.move(to:q):p.addLine(to:q)};ctx.stroke(p,with:.color(PZ.maze),style:StrokeStyle(lineWidth:max(3,cell * 0.22),lineCap:.round,lineJoin:.round))}
        ctx.draw(Text("↓").font(.system(size:cell * 0.8,weight:.bold)).foregroundStyle(PZ.maze),at:CGPoint(x:(CGFloat(puzzle.entranceCol)+0.5) * cell,y:cell * 0.35))
        // Meta con halo del color del juego (solo esta capa lleva sombra).
        ctx.drawLayer { layer in
            layer.addFilter(.shadow(color:PZ.maze.opacity(0.7),radius:cell * 0.25))
            layer.draw(Text("★").font(.system(size:cell * 0.55)).foregroundStyle(PZ.maze.mix(with:.white,by:0.15)),at:CGPoint(x:(CGFloat(puzzle.exitCol)+0.5) * cell,y:(CGFloat(puzzle.rows)-0.5) * cell))
        }
        // Ficha del jugador en la cabeza del camino: bola con volumen (degradado
        // vertical, brillo arriba y halo). Es solo dibujo; no cambia el movimiento.
        if let head=path.last {
            let d=max(6,cell * 0.46)
            let rect=CGRect(x:(CGFloat(head.col)+0.5) * cell-d/2,y:(CGFloat(head.row)+0.5) * cell-d/2,width:d,height:d)
            let ball=Path(ellipseIn:rect)
            ctx.drawLayer { layer in
                layer.addFilter(.shadow(color:PZ.maze.opacity(0.6),radius:cell * 0.18))
                layer.fill(ball,with:.linearGradient(Gradient(colors:[PZ.maze.mix(with:.white,by:0.30),PZ.maze.mix(with:.black,by:0.15)]),
                                                     startPoint:CGPoint(x:rect.midX,y:rect.minY),endPoint:CGPoint(x:rect.midX,y:rect.maxY)))
            }
            ctx.stroke(ball,with:.linearGradient(Gradient(colors:[.white.opacity(0.55),.clear]),
                                                 startPoint:CGPoint(x:rect.midX,y:rect.minY),endPoint:CGPoint(x:rect.midX,y:rect.midY)),lineWidth:1)
        }
    }
}

// MARK: - Floating D-pad

enum PZDPadDirection: Equatable {
    case up, down, left, right
    var delta: (dr: Int, dc: Int) {
        switch self {
        case .up:    return (-1, 0)
        case .down:  return (1, 0)
        case .left:  return (0, -1)
        case .right: return (0, 1)
        }
    }
}

/// Floating on-screen D-pad: a draggable knob inside a circular base, snapped
/// to the four cardinal directions and auto-repeating while held. Replaces
/// dragging a finger over the board itself, which made it too easy to
/// mis-trigger an accidental backtrack.
struct PZJoystick: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    let tint: Color
    let onStep: (_ dr: Int, _ dc: Int) -> Void

    private let baseSize: CGFloat = 112
    private let knobSize: CGFloat = 48
    private let travel: CGFloat = 32
    private let deadZone: CGFloat = 12
    private let repeatDelay: Duration = .milliseconds(260)
    private let repeatInterval: Duration = .milliseconds(140)

    @State private var knobOffset: CGSize = .zero
    @State private var activeDirection: PZDPadDirection?
    @State private var repeatTask: Task<Void, Never>?

    var body: some View {
        ZStack {
            Circle().fill(.ultraThinMaterial)
            Circle().strokeBorder(tint.opacity(0.28), lineWidth: 1.5)
            arrows
            // Pomo con la receta común de volumen (ficha encendida con halo).
            Color.clear
                .frame(width: knobSize, height: knobSize)
                .pzVolume(tint, glow: true, circle: true)
                .offset(knobOffset)
                .animation(activeDirection == nil ? .spring(response: 0.3, dampingFraction: 0.62) : nil,
                           value: knobOffset)
        }
        .frame(width: baseSize, height: baseSize)
        .contentShape(Circle())
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged(handle(_:))
                .onEnded { _ in release() }
        )
        .onDisappear { release() }
        .accessibilityElement(children: .ignore)
        .accessibilityAction(named: AppLanguage.text("Arriba", "Up")) { onStep(-1, 0) }
        .accessibilityAction(named: AppLanguage.text("Abajo", "Down")) { onStep(1, 0) }
        .accessibilityAction(named: AppLanguage.text("Izquierda", "Left")) { onStep(0, -1) }
        .accessibilityAction(named: AppLanguage.text("Derecha", "Right")) { onStep(0, 1) }
        .accessibilityLabel(AppLanguage.text("Mando direccional", "Directional control"))
        .accessibilityHint(AppLanguage.text("Deslízalo hacia arriba, abajo, izquierda o derecha para moverte por el laberinto", "Swipe up, down, left or right to move through the maze"))
    }

    private var arrows: some View {
        VStack(spacing: 0) {
            chevron("chevron.up")
            Spacer(minLength: 0)
            HStack {
                chevron("chevron.left")
                Spacer(minLength: 0)
                chevron("chevron.right")
            }
            Spacer(minLength: 0)
            chevron("chevron.down")
        }
        .padding(16)
        .frame(width: baseSize, height: baseSize)
        .allowsHitTesting(false)
    }

    private func chevron(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .font(.system(size: 13, weight: .bold))
            .foregroundStyle(tint.opacity(0.4))
    }

    private func handle(_ value: DragGesture.Value) {
        let t = value.translation
        let rawMagnitude = (t.width * t.width + t.height * t.height).squareRoot()
        let magnitude = min(rawMagnitude, travel)
        if magnitude > 0 {
            let angle = atan2(t.height, t.width)
            knobOffset = CGSize(width: cos(angle) * magnitude, height: sin(angle) * magnitude)
        }

        guard rawMagnitude > deadZone else {
            if activeDirection != nil { stopRepeating() }
            return
        }

        let direction: PZDPadDirection = abs(t.width) > abs(t.height)
            ? (t.width > 0 ? .right : .left)
            : (t.height > 0 ? .down : .up)

        if activeDirection != direction {
            activeDirection = direction
            startRepeating(direction)
        }
    }

    private func startRepeating(_ direction: PZDPadDirection) {
        repeatTask?.cancel()
        onStep(direction.delta.dr, direction.delta.dc)
        repeatTask = Task { @MainActor in
            do { try await Task.sleep(for: repeatDelay) } catch { return }
            while !Task.isCancelled {
                onStep(direction.delta.dr, direction.delta.dc)
                try? await Task.sleep(for: repeatInterval)
            }
        }
    }

    private func stopRepeating() {
        repeatTask?.cancel()
        repeatTask = nil
        activeDirection = nil
    }

    private func release() {
        stopRepeating()
        knobOffset = .zero
    }
}
#endif
