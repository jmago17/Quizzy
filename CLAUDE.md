# Quizzy

Juegos de Kaffa (Murdoku, Decoder, Wordle...) como app iOS/iPadOS independiente. Uso personal.
Origen del código: `Shared/Games` de Kaffa (repo `Siftly`, commit `944663d`).

## Diseño

Diseño «Noche»: una sola apariencia, oscura, en la línea de Murdoku. Especificación en `docs/DISENO.md`.
Tokens en `Quizzy/Games/PuzzleDesignSystem.swift` (`PZColor`, `PZFont`, `PZRadius`) y fondo/cabecera en
`Quizzy/Support/HostDesign.swift`. No reintroducir serif, filetes de color ni colores de sistema.

## Compilar

    export DEVELOPER_DIR=/Applications/Xcode-beta.app/Contents/Developer
    xcodebuild build -project Quizzy.xcodeproj -scheme Quizzy -configuration Debug \
      -destination 'generic/platform=iOS Simulator' CODE_SIGN_IDENTITY=-

`Quizzy.xcodeproj` está versionado y se genera con XcodeGen (`xcodegen generate` desde `project.yml`).
Regenerar solo al añadir/quitar ficheros o cambiar `project.yml`.

## Identidad en App Store Connect (IMPORTANTE)

- **Desde 2026-11-15 (noche): app propia "Kuizzy"** (ASC app 6835185679, bundle ID `com.maromeapps.quizzies`,
  equipo `ES2766ARHJ`). "Quizzy" está cogido por otra cuenta. Desde 2026-11-24 también se ve "Kuizzy" bajo el icono del iPhone y del
  reloj (`CFBundleDisplayName`); antes ponía "Quizzy". Target, scheme y producto siguen llamándose `Quizzy`.
  Es OTRA app en el dispositivo: el progreso de la instalación vieja no pasa.
- Antes (builds 20–22): bundle ID prestado `com.maromeapps.quotamini` (app QuotaMini 6822259409, abandonada;
  grupo "Personal"). Ya no se usa; queda por limpiar.
- **Xcode Cloud** (producto "Quizzy", repo `jmago17/Quizzy`): workflow "Default" (build en cada push a `main`) e
  "Internal TestFlight Build" (archive → TestFlight interno, solo manual). Sus builds son `INTERNAL_ONLY`: NO valen para
  testers externos. Para eso está "External TestFlight Build" (`e1b67099-d55d-4598-9dc6-ce1673bd750e`, copia con
  `buildDistributionAudience: APP_STORE_ELIGIBLE`, solo manual, creada por API el 2026-11-24). Xcode Cloud pone su propio número de build;
  subir solo desde ahí (si se sube a mano un número mayor, ajustar el "next build number" del producto).
- **GitHub Actions** (`.github/workflows/build.yml`, workflow "Build"): DESACTIVADO el 2026-12-14 (`gh workflow disable Build`)
  por cuota de minutos. Fallaba en cada push desde el 2026-12-09 (runner con Xcode 26.6 / SDK iOS 26.5). No es señal de
  nada: la comprobación real es el build local y Xcode Cloud. Reactivar con `gh workflow enable Build` si hace falta.
- TestFlight: grupo interno "Internal" con dos testers (correos fuera del repo).
- **Regla desde 2026-11-27 (Josu):** tras cada cambio con build y tests en verde, ya en `main`, lanzar "Internal TestFlight Build"
  sin preguntar. Si algo falla, no se lanza y se dice qué falló. El externo («Público») sigue siendo solo cuando lo pida.
- La 1.ª archive de Xcode Cloud (run 2) falló en "Preparing build for App Store Connect" porque el proyecto aún tenía
  el bundle ID de QuotaMini (visto en el log de exportación). Con `com.maromeapps.quizzies` la run 4 (2026-11-16,
  lanzada por API: POST `/v1/ciBuildRuns`) subió el build 4 → VALID en TestFlight. En la app también hay un build 22.
  Ojo: Xcode Cloud numera 4, 5… por debajo de ese 22.

## Subir a TestFlight a mano

Archivar con `-configuration Release -destination 'generic/platform=iOS'` y exportar con
`method=app-store-connect`, `destination=upload`, `-allowProvisioningUpdates` (sin `-authenticationKey*`).
- Con la sesión de Apple ID de Xcode funciona SOLO si el llavero está desbloqueado (por SSH da
  `User interaction is not allowed` / "Failed to Use Accounts"; se arregla con un `Run` manual desde Xcode).
- La clave API `AW7HJ2N6AV` (`~/.appstoreconnect`, issuer en `issuer_id`) NO puede crear certificados de
  distribución ("Cloud signing permission error"): su rol no es Admin. Sirve para consultas y TestFlight.

## Bitácora

- 2026-11-14: icono (AppIcon 1024, recortado de un original con esquinas blancas), bundle ID prestado,
  build 20 en TestFlight. Murdoku: tocar casilla ocupada quita al sospechoso; el seleccionado ya colocado
  se mueve al tocar otra casilla. Build 21 archivado pero no subido (llavero bloqueado).
- 2026-11-15 — Anygram lento + flujo de fin de partida:
  - **Lentitud (causa probable, sin medir en dispositivo):** `dragLocation` era `@State` de todo `AnygramGame`;
    cada evento del dedo reconstruía tablero, lista de palabras y fondo, y `puzzle.boardCells` recreaba el
    diccionario en cada acceso. Ahora la rueda es `AnygramWheel` (estado del dedo local), `boardCells` se calcula
    una vez en `init` y las casillas reveladas se calculan como `Set` una vez por render.
  - **"Siguiente" / "Jugar otro" (causa probable):** la hoja de resultado cerraba y a los 250 ms (fijo) mandaba una
    notificación que cambiaba `route` del hub; si la hoja aún se descartaba (más lento en dispositivo, con el confeti
    Metal) la navegación se perdía o dejaba pantalla vacía. Ahora `PZPendingNav` guarda la acción y la lanza en el
    `onDisappear` de la hoja (red de seguridad a los 2 s); "otro del mismo tipo" ya no pasa por `route = nil` (el
    pop+push seguidos) sino que cambia `route` a la partida nueva directamente, y el destino lleva `.id(item.id)`
    para no heredar el estado de la partida anterior. Afecta a todos los juegos con `PZResultSheet` y a Murdoku.
  - **No reproducido en simulador antes del arreglo:** en el simulador el flujo ya funcionaba con 250 ms, así que
    el arreglo se basa en análisis de código, NO en un fallo reproducido. No verificado en iPhone real.
  - Verificación en simulador: `anygram_flow.sh <tag>` (en `Quizzy-20261114/`, fuera del repo) + UI tests en
    `rotador/UITests/AnygramFlowUITests.swift`. Gancho DEBUG: `NR_AUTOWIN=1` termina el primer Anygram al abrirlo.
  - Descartado: el flujo "Siguiente" falla por `puzzle(kind)` nil (en el simulador sí había partida generada).
- 2026-11-15 — Anygram: precalculado (el arranque ya no genera nada de Anygram):
  - **Medido** (simulador, `PZGEN` en el log solo DEBUG): `AnygramPuzzle.generate` en español tarda **~10 s en Release**
    (~24 s Debug); todos los demás juegos <0,4 s. Antes se regeneraba en cada arranque: la tarjeta no aparecía hasta
    terminar y "Jugar otro Anygram" esperaba igual. El inglés es una lista fija (instantáneo).
  - Ahora: (1) el Anygram diario se guarda en `PuzzleSnapshotStore` (`Grid.anygram`; `AnygramPuzzle` es Codable,
    letras como String); (2) `AnygramPrefetch.ensureReady` (en segundo plano, prioridad utility, de uno en uno)
    precalcula el diario de mañana (semilla determinista por fecha → mismo puzzle que se generaría mañana) y deja
    un aleatorio listo para "Jugar otro"/"Generar otro" (`take` lo consume y se rellena); (3) si hoy no hay
    snapshot (primera apertura o día sin precalcular) se usa `AnygramDefault` (`AnygramDefaultData.swift`, JSON
    embebido, id `any-2654206256`) como "el de hoy" mientras no esté completado; si ya está completado y no hay
    snapshot, se genera el real (≈10 s, caso raro).
  - Efecto en medida: instalación limpia → 11 tarjetas a los 4 s sin generar Anygram; en 2º plano quedan guardados
    el snapshot de mañana y el aleatorio; "Jugar otro Anygram" con precalculado: 3,5 s hasta ver el juego nuevo
    (incluye cierre de hoja; sin precalculado eran ~24 s en Debug).
  - Límite: el primer día el "de hoy" es el embebido, no el diario por fecha (a partir de mañana vuelve a coincidir
    entre dispositivos). El generador en sí NO se ha optimizado (cambiaría los puzzles por semilla); 10 s de CPU
    al día en segundo plano. No medido en iPhone real. Otros juegos no necesitan esto (<0,4 s).
  - Al añadir ficheros hay que `xcodegen generate` (el .xcodeproj está versionado): falló el build hasta hacerlo.
- 2026-11-15 (tarde): `main` = diseño «Noche» (`diseno/noche-20261115`) + fix Anygram, sin conflictos. Build subido a 22;
  archivo OK pero export FALLA (llavero bloqueado: "Cloud signing permission error"); falta `Run` manual desde Xcode y repetir `ship.sh`.
  → Tras el `Run` manual: **build 22 subido** (commit `5609022`, incluye la revisión del diccionario). Funcionó con solo
  `-allowProvisioningUpdates` (sesión Apple ID de Xcode), SIN los flags `-authenticationKey*` (con ellos fue el fallo de
  "Cloud signing"; no se ha probado si con llavero abierto también fallaría).
- 2026-11-15 (tarde) — revisión del diccionario y de los generadores (todo verificado con el harness salvo lo dicho):
  - **Ñ:** los JSON no tenían NINGUNA Ñ (SEÑOR era SENOR; el teclado tenía tecla Ñ inútil). Restaurada con frecuencias
    de subtítulos (`Tools/lexicon/enie.py`); sustitución en el sitio. El relleno de la sopa en español lleva Ñ.
  - **Crucigramas no deterministas en español:** `PuzzleGenerator.swift` (autodefinido) y `MiniCrossword.swift`
    recorrían Dictionary/Set sin ordenar (solo el inglés ordenaba): misma semilla → otro tablero en otro proceso.
    Ordenado. Nuevo modo `--mode fingerprint` (dos procesos); comprobado que FALLA con el código viejo.
  - **Anygram:** el léxico (bases jugables) se recalculaba en cada puzzle (29 M comparaciones, ~10 s). Ahora
    `AnygramLexicon.shared` (0,13 s una vez). Comprobado IGUAL al viejo en 8 semillas con los datos de entonces.
    Además tope de búsqueda determinista `searchStepLimit = 20_000`: máx. 7 s → 0,9 s (Mac, -O, 100 semillas);
    cambia el tablero del 27 % de semillas, calidad igual (10,74 vs 10,84 palabras de media).
  - **"Jugar otro" seguía pareciendo no hacer nada** cuando no había precalculado: la partida terminada seguía en
    pantalla sin señal mientras se generaba. El UI test daba FALSO POSITIVO (esperaba un texto que también está en la
    partida vieja); ahora exige que cambien las letras de la rueda (`accessibilityValue` de la rueda). Añadido aviso
    "Preparando otro …" (`preparingKind` en `PuzzlesScreen`). Release en simulador: 3,0 s sin precalculado, 2,9 s con
    él, desde el toque (incluye cierre de hoja). Debug: 13–21 s (no representativo).
  - **Escalera de palabras:** eliminada (ya no se ofrecía; era código muerto). Queda el `case .ladder` para decodificar.
  - **Listas:** `common_words` sin 162 nombres propios/inglés/regionalismos; nuevo `answer_words.json` (sin
    conjugaciones) para soluciones de Quartiles y Sopa; Wordle: 162 respuestas sustituidas en el sitio (conjugaciones,
    nombres, inglés, palabrotas) + ÑANDU; el Wordle de hoy y los 3 siguientes no cambian. Pistas: 146 reescritas a mano,
    MARICA y 7 rarezas fuera, 86 palabras cortas nuevas. Hashtag: 4 → 124 plantillas.
  - **Autodefinido:** con el banco nuevo 1/40 semillas no llegaba a la densidad mínima y caía al fijo de puzzles.json
    (hipótesis "es el orden fijo" DESCARTADA: con solo el orden fijo pasa; con solo las pistas nuevas falla). Ahora
    reintenta con semillas derivadas (el intento 0 es el de siempre).
  - Efecto en partidas empezadas: sopa/quartiles/crucigramas/anygram de hoy están en snapshot → no cambian. Hashtag
    de hoy SÍ puede cambiar (no tiene snapshot y cambió el número de plantillas).
  - Fuentes y límites: `Tools/lexicon/README.md`. Quedan conjugaciones que el etiquetador no ve (RUEGA, COMPRENDIO) y
    ~1.400 pistas sin revisar una a una. Nada de esto probado en iPhone real.
- 2026-11-16 — Anygram: lag al deslizar que crece con las palabras encontradas (reportado en iPhone):
  - Hipótesis principal (NO medida en dispositivo): cada chip de palabra (`PZDefinableWord`) llamaba a
    `UIReferenceLibraryViewController.dictionaryHasDefinition` (síncrona, lenta) sin caché, y todo `AnygramGame` se
    re-evaluaba en cada letra seleccionada y cada segundo (timer). Coste ∝ palabras encontradas → encaja con el síntoma.
  - Arreglo: caché en `PZDictionary` (también la usan Sopa, Wordle, Quartiles); tablero y tira de palabras pasan a
    `AnygramBoard`/`AnygramFoundStrip` (`Equatable` + `.equatable()`), que no se recalculan con letras ni segundero.
  - Descartado: `PuzzleProgress` (solo escribe al enviar palabra y cada 5 s, no durante el deslizamiento).
  - Verificado: build + UI tests Anygram en simulador (Release). El lag en sí NO se ha reproducido ni medido: confirmar en iPhone.
  - Scripts `anygram_flow*.sh` actualizados al bundle ID nuevo.
- 2026-11-16 — Anygram con "carisma" (prueba solo en este juego, a petición de Josu: "parece una hoja de Excel"):
  fondo `AnygramBackdrop` (resplandores del color del juego sobre el marino), casillas `AnygramTile` con volumen
  (degradado, brillo arriba, sombra; al descubrirse se llenan de rosa y la letra entra con rebote en ola por fila/columna),
  rueda con disco radial y fichas `AnygramWheelLetter` en relieve. **Rompe a propósito "sin sombras" de `docs/DISENO.md`**:
  si gusta, extender al resto y actualizar la especificación. Capturas en `Quizzy-20261114/shots-anygram/carisma/`
  (fuera del repo). Gancho DEBUG `NR_ANYFOUND=n` (con `NR_GAME=anygram`) descubre n palabras para capturas.
  Sin ver en iPhone real ni comprobar fluidez de las sombras con muchas casillas.
- 2026-11-17 — Diseño con volumen en toda la app + celebración Metal (versión 0.1.1, para que TestFlight la muestre arriba):
  - Base en `PuzzleDesignSystem.swift` (sección "Volumen"): `PZGameBackdrop(color:)` (resplandor del color del juego) y
    `.pzVolume(...)` (ficha con degradado, brillo arriba y sombra). Sustituye a "sin sombras" de `docs/DISENO.md` en los
    tableros (portada y tarjetas siguen planas). Anygram pasa a TURQUESA (`PZ.anygram` 3FD3C6) a petición de Josu.
  - Aplicado: Wordle, Quartiles, Sopa (versión ligera: sin sombra por casilla), Autodefinido/Mini (papel claro intacto;
    volumen en teclado y marco), Laberinto (marco, bola de jugador, meta con halo), Hashtag, Murdle (casillas de la
    rejilla lógica), Decoder (solo fondo: ya tenía relieve propio). Trivia/Números retocados pero NO se ofrecen.
  - **Murdoku, con cuidado:** solo fondo, una sombra bajo el tablero, bisel fino en cada casilla y ficha de sospechoso
    seleccionada con volumen. Sin tocar lógica, tamaños, colores de estancias ni retratos. Revisado en captura.
  - Celebración (`PZResultSheet.swift` + `PZShaders.metal`, `ShaderLibrary`): insignia con volumen y brillo metálico
    (`pzShine`), onda expansiva sobre la hoja (`pzShockwave`, no verificable en capturas fijas), partículas del color
    del juego + oro + blanco, mezcla aditiva y escamas metálicas que destellan. **Bug viejo arreglado:** la simulación
    iba en píxeles sin escala → en @3x el confeti salía a 1/3 de tamaño y velocidad ("polvo").
  - Hecho con 3 subagentes en worktrees (ficheros disjuntos) + Murdoku a mano. Verificado: build, UI tests Anygram
    (Release), capturas de los 11 juegos y de la celebración. Sin ver en iPhone: fluidez de sombras (Hashtag, Sopa).
- 2026-11-18 — Quartiles → **Trocitos** (es) / Snippets (en); las palabras de 4 fichas son "joyas". Motivo: nombre y
  juego venían de Apple News+. El enum interno sigue siendo `.quartiles` (ids, progreso y semillas no cambian).
  - **Bug de victoria arreglado:** ganaba al encontrar las 5 joyas sin mirar puntos (5 × 18 = 90 → "conseguido con 98"
    fue suerte). Ahora `isComplete` = 5 joyas Y `score >= goalScore`; `goalScore = min(100, maxScore)` para no pedir
    algo imposible si un tablero no da 100. Tras la 5ª joya sin llegar, aviso "te faltan X puntos". Sin test unitario.
  - Celebración: el confeti dentro de la hoja pasa a **fuegos artificiales a pantalla completa** (`PZFireworks.launch`):
    UIWindow propia transparente, sin toques (`hitTest` → nil), nivel `.alert + 1`, con MTKView; ~10 cohetes con estela
    que estallan en esfera, anillo o sauce dorado; se quita sola a los 4,6 s. También en Murdoku (`MurdokuClosedSheet`).
    `PZCelebrationView` eliminado. Verificado grabando vídeo del simulador (`simctl io recordVideo` + extraer fotogramas
    con AVAssetImageGenerator; las capturas sueltas engañan porque el simulador renderiza lento). Sin ver en iPhone.
  - Mismo motivo (marcas de NYT y de G.T. Karber): Wordle → **Palabro**, Murdle → **Elemental** (solo el nombre
    visible y el texto de compartir; el enum sigue `.wordle`/`.murdle`). Josu descartó antes "Cinco"/"Coartada" (sonaban mal).
  - Murdoku → **Sabueso** (en: Sleuth), por la posible marca de unos libros de puzles (sin comprobar). Tipos y
    ficheros internos siguen llamándose Murdoku.
- 2026-11-20 — Anygram: **cada 3 palabras extra se revela gratis una letra** (sin penalización; `AnygramGame.extrasPerFreeLetter`).
  Se concede solo al llegar a 3, 6, 9… extras en `submit()`; la casilla se guarda en `fill` como las pistas pagadas, así que
  al reabrir no se regala otra vez. Contador `· n/3` junto a OTRAS y línea nueva en las reglas. Verificado: build iOS. Sin
  probar jugando (ni simulador ni iPhone).
- 2026-11-20 — **App de Apple Watch** (target `QuizzyWatch`, bundle `com.maromeapps.quizzies.watchkitapp`, watchOS 26.0,
  embebida en la de iOS → llega por el mismo TestFlight). Juegos: Palabro, Anygram, Trocitos, Laberinto y Decoder.
  - **Modelos compartidos, no copiados:** los ficheros Foundation puros pasan a `#if os(iOS) || os(watchOS)` y entran en
    el target del reloj por ruta (lista en `project.yml`). `WordlePuzzle`/`LetterResult`/`WordleOutcome` y `MazePuzzle` se
    movieron TAL CUAL a `WordleModel.swift` y `MazeModel.swift` (estaban en ficheros de vista con UIKit); se añade
    `WordlePuzzle.evaluate`. Solo 5 JSON van al reloj (sin `puzzles`, `trivia_questions`, `natural_clues`).
  - Vistas en `QuizzyWatch/` (todas nuevas). Diarios con las MISMAS semillas que el iPhone (`PuzzleSeed`); Anygram y
    Trocitos se generan en segundo plano y se congelan en `PuzzleSnapshotStore`, como en iOS. Laberinto del reloj 8×10
    con id `w-m-gen-…` (el del iPhone es 12×16). **Progreso local al reloj: NO se sincroniza con el iPhone.**
  - Palabro: entrada de texto del sistema (teclado/garabato/dictado), normaliza tildes y conserva la Ñ. Anygram: rueda
    para deslizar + tablero en Canvas (tocar = tablero grande con palabras); misma letra gratis cada 3 extras
    (`AnygramRules.extrasPerFreeLetter`, duplicado del valor iOS). Laberinto: deslizar = corre hasta el cruce.
  - **Decoder:** juego de Kaffa (`DecoderCore.swift`, idéntico al de Siftly). La vista de Kaffa (`Watch/WatchDecoderView.swift`,
    un "aparato" con antenas, 7 segmentos y pomo) NO se trajo: Josu pidió quitar el diseño de trasto físico. Vista nueva:
    7 filas limpias, la Corona elige color, tocar casilla/muestra = colocar, ✓ = probar, bombilla = pista de la última fila.
  - Gancho DEBUG: `QW_GAME=wordle|anygram|quartiles|maze|decoder` abre ese juego al lanzar (capturas sin tocar).
  - Verificado: build iOS con el Watch embebido y build watchOS (simulador); capturas en un Watch Series 12 42 mm temporal
    (ya borrado) de portada y los 5 juegos, con 3 ajustes de maquetación tras verlas. **NO verificado:** jugar tocando
    (el simulador es headless), Corona real, tiempos de generación de Anygram en un reloj de verdad (en el simulador
    corre con la CPU del Mac), y la firma/archive en Xcode Cloud con el App ID nuevo del reloj (puede pedir
    registrarlo en el portal la primera vez).
  - TestFlight: la 1.ª archive con el reloj (run 16) falló al exportar: `Automatic signing cannot register bundle
    identifier "com.maromeapps.quizzies.watchkitapp"` (Xcode Cloud no da de alta App IDs). Registrado por API con la clave
    `AW7HJ2N6AV` (`asc bundle-ids create`, id `7P838AFK7A`; esa clave SÍ puede crear bundle IDs aunque no certificados).
    Run 17 → **build 17 VALID en TestFlight** (2026-11-20). Recordatorio: el workflow de TestFlight es manual; el push
    solo lanza "Default" (compila, no sube). Lanzar con `asc xcode-cloud run --app 6835185679 --workflow "Internal
    TestFlight Build" --branch main`.
- 2026-11-20 (tarde) — Reloj, tras probarlo Josu en la muñeca (build 17):
  - **Trocitos fuera del reloj** ("no es viable": 20 fichas no caben). Borrada `WatchTrocitosView.swift`; en iOS sigue igual.
  - **Anygram:** rueda ~25 % mayor (radio 0,36; antes 0,33 y con una línea de estado encima). La palabra en curso/aviso va
    en el CENTRO de la rueda y los contadores en sus esquinas; tablero al 27 % de alto. **Decoder:** fichas = barras
    redondeadas que llenan el ancho (antes círculos de ~14 pt con huecos). En ambos, mientras se juega no hay título y el
    contenido sube 18 pt (`.padding(.top, -18)`) para usar la franja vacía bajo la hora; quitar solo el título NO libera
    ese espacio (comprobado en captura).
  - **Brinco** (en: Hop), juego nuevo SOLO del reloj (`WatchJumpView.swift`): saltador vertical sin fin con un quokka
    dibujado con formas (`Quokka.draw`, también es el icono de la portada). No es `PuzzleKind` (el iPhone no lo conoce):
    ruta `WatchArcade.jump`, por eso la portada usa `NavigationPath`. Control: la Corona fija la posición horizontal
    (`digitalCrownRotation` 0…1 continuo = da la vuelta por los bordes); alternativa, arrastrar el dedo. Ramas: hoja,
    azul (se mueve), seca (un salto) y flor (rebote largo); hueco vertical siempre < 70 pt (altura del salto). Récord en
    `watch.jump.best`. Física en `JumpWorld` (clase fuera de SwiftUI) + `TimelineView` + Canvas.
    Ganchos DEBUG: `QW_GAME=jump` y `QW_JUMP_DEMO=1` (piloto automático para capturas).
  - Verificado: builds watchOS e iOS (Watch embebido) y capturas en un Watch 42 mm temporal (borrado) de portada,
    Anygram, Decoder y Brinco (reposo, en marcha con piloto automático, fin de partida). **NO verificado:** la Corona
    (el simulador headless no la mueve): la sensibilidad de Brinco (`.medium`, una vuelta ↔ cuánto recorrido) está SIN
    probar y es lo primero a ajustar en el reloj; tampoco el arrastre ni la fluidez real a 60 fps.
- 2026-11-21 — **Trocitos (iPhone): ayuda de color.** Idea de Josu: agrupar las joyas por colores y que jugar palabras
  cortas vaya revelando el color de las fichas. Cada joya tiene un color; las fichas empiezan sin color; cada 3 palabras
  que NO son joya se colorea una ficha de la primera joya pendiente (en orden de palabra). Fichas del mismo color = misma joya.
  - **Cambio sobre lo pedido:** la primera ayuda de cada joya colorea DOS fichas (una sola ficha de un color no dice nada).
    Colorear una joya entera = 3 ayudas = 9 palabras cortas; aun así hay que ordenar las 4 fichas.
  - Sin estado guardado: `TrocitosHints.colorGroups` lo deriva de `found`. Si el jugador encuentra él la joya que se
    coloreaba, esas ayudas pasan a la siguiente (no se pierden). Las joyas encontradas (también con la bombilla) se
    colorean enteras y su chip en la lista lleva su color. Contador «🎨 n/3» junto a PALABRAS; aviso «¡pista de color!».
  - Lógica en `Quizzy/Games/TrocitosHints.swift` (Foundation pura) con test: `python3 Tests/Trocitos/run.py` (14 checks).
    Gancho DEBUG: `NR_TROFOUND=n` (n palabras cortas, sin guardar) y `NR_TROGEM=1` (añade una joya), con `NR_GAME=quartiles`.
  - Verificado: test PASS, build iOS, capturas en simulador con 7 y 13 palabras. Sin probar jugando ni en iPhone; sin
    valorar si 3 palabras por ayuda es mucho o poco (constante `TrocitosHints.wordsPerHint`).
- 2026-11-21 — **Brinco iba a "un fotograma cada 3 s" en el reloj (build 18/21). Arreglado.**
  - Causa (MEDIDA en simulador con `QW_JUMP_FPS=1`): la física daba 61 pasos/s pero el Canvas se dibujaba 0 veces/s.
    SwiftUI no repinta un `Canvas` si lo que captura su cierre es idéntico al del fotograma anterior, aunque esté dentro de
    un `TimelineView(.animation)`; solo se repintaba al cambiar un `@State` (el marcador). Arreglo: el cierre captura
    `timeline.date`. Tras el arreglo: 61 pasos/s y 61 dibujados/s.
  - **Por qué no lo vi antes:** solo lo había probado con el piloto automático (`QW_JUMP_DEMO`), que sube sin parar y
    cambia el marcador a menudo, y en capturas fijas. Lección: un juego en tiempo real se verifica midiendo dibujados/s
    (`QW_JUMP_FPS=1` arranca sin piloto y lo imprime por consola: `simctl launch --console-pty`), no con capturas.
  - Descartado: rendimiento del reloj y `TimelineView` limitado por watchOS (el fallo sale igual en el simulador).
  - Sin comprobar en el reloj real: que ahora vaya fluido allí, y la sensibilidad de la Corona (sigue sin poder probarse).
- 2026-11-21 — **Dos juegos de acción más en el reloj: Marcianitos y Escuadrón** (pedidos como "tipo Galaga" y "tipo
  1943"; son originales del género, con dibujos propios en Canvas, sin nombres, personajes ni insignias de aquellos).
  - Base común `QuizzyWatch/WatchArcade.swift`: protocolo `ArcadeWorld` (estado + física + dibujo, fuera de SwiftUI) y
    `WatchArcadeStage` (bucle, Corona 0…1 sin dar la vuelta, arrastre, inicio/fin, récord `watch.<id>.best`). Brinco NO
    se ha migrado a esta base (funciona y lleva su propio bucle). `WatchArcade` (portada) tiene ya 3 casos.
  - **Marcianitos** (`WatchAliensView.swift`): formación 6×4 que se mece; algunos bajan en picado hacia la nave; disparo
    automático (máx. 3); 3 vidas; oleadas cada vez más agresivas. 10/25 puntos (formación/picado) + 50 por oleada.
  - **Escuadrón** (`WatchPlanesView.swift`): avión sobre mar con scroll, islas; cazas, acróbatas en zigzag y bombarderos
    (4 impactos, disparan apuntando, sueltan «P» = triple disparo 10 s o corazón); 3 vidas; sube de nivel cada 20 s.
  - Fallo encontrado EN CAPTURA y arreglado: si el lienzo cambiaba de tamaño tras arrancar, la nave quedaba fuera de
    pantalla (el mundo guardaba el alto antiguo). Ahora `resize(_:)` en los tres juegos, también en Brinco.
  - Ganchos DEBUG: `QW_GAME=aliens|planes`, `QW_FPS=1` (arranca sin piloto e imprime pasos/dibujados por segundo; en
    Marcianitos también cada golpe, `QWHIT`), `QW_DEMO=1` (piloto automático).
  - Verificado en simulador: 61 dibujados/s en los tres juegos SIN piloto; capturas en marcha y de fin de partida; build
    iOS con el Watch embebido. **NO verificado:** nada en reloj real; la Corona (sensibilidad `.medium` sin probar, igual
    que en Brinco); la DIFICULTAD: el piloto de prueba (torpe: se pone debajo de los que bajan) pierde las 3 vidas en
    11–18 s en Marcianitos y aguanta ~35 s en Escuadrón. Ya se suavizó una vez la 1.ª oleada (sin bombas en picado,
    todo más lento); si Josu dice que es difícil, tocar `diveT`, `bombT` y `bombSpeed` en `AlienWorld.step`.
- Pendiente: "next build number" de Xcode Cloud a 23 — no está en la API pública; hacerlo en la web de ASC.
- Pendiente: la copia `verify/` (en `Quizzy-20261114/`) difiere en `MurdleGame.swift`; no tiene este arreglo.
- 2026-11-15: rama `diseno/noche-20261115` — especificación `docs/DISENO.md` y su aplicación a tokens,
  portada y ajustes. Compilado en el Mac (Xcode 27.3, simulador): BUILD SUCCEEDED; tests Decoder y
  GamesLanguage PASS. Capturas de portada (iPhone/iPad) y de seis juegos revisadas. Arreglo tras verlas:
  el resalte de cursor/palabra del Autodefinido va sobre el papel claro (antes dejaba la casilla oscura).
  Sin probar tocando; sin mirar ajustes, hojas de resultado, Decoder, Anygram, Hashtag ni Murdle.
- 2026-11-21 — **Trocitos (iPhone): ayuda de color dosificada (2.ª versión).** Josu: «así es demasiado fácil».
  - Medido sobre los 12 puzles de `puzzles.json`: entre 93 y 240 palabras cortas por tablero (mediana 132). Con la 1.ª
    versión (una ficha cada 3 palabras, sin tope) bastaban 9 para colorear una joya entera y 45 para las cinco: la ayuda
    acababa resolviendo el tablero. Además coloreaba en orden de palabra (las dos primeras fichas = el arranque de la joya).
  - Ahora: una ayuda = una PAREJA de fichas de una joya pendiente, y como mucho una ayuda por joya (nunca más de 2 de 4).
    La pareja no es contigua en la palabra (1.ª+3.ª en joyas pares, 2.ª+4.ª en impares). Coste creciente
    `TrocitosHints.costs = [3, 4, 5, 6, 7]` → ayudas a las 3, 7, 12, 18 y 25 palabras cortas; tope 10 fichas coloreadas.
    El contador «🎨 n/coste» desaparece cuando ya no queda ayuda útil. Sigue sin estado guardado y la ayuda sigue pasando a
    la siguiente joya si el jugador encuentra la que tenía pareja. Desaparece `wordsPerHint`. Regla de PZRules actualizada.
  - Verificado: `python3 Tests/Trocitos/run.py` (20 checks), build iOS, capturas en simulador con 7 y 40 palabras.
    **Sin verificar:** que esta dosis sea la buena jugando (es un criterio mío, no medido con jugadores); se ajusta en `costs`.
    Alternativas no hechas: que la ayuda cueste puntos, o que haya que pedirla en vez de salir sola.
- 2026-11-21 — **Reloj: Corona menos sensible en Brinco, Marcianitos y Escuadrón.** Josu lo pidió tras probar el build 24.
  `digitalCrownRotation(... sensitivity: .medium)` → `.low` en `WatchArcade.swift` y `WatchJumpView.swift` (Decoder ya
  estaba en `.low` y no se toca). Solo verificado que compila: el simulador headless no mueve la Corona. Si en el reloj
  sigue nerviosa, `.low` es el mínimo de la API: el siguiente paso es ampliar el rango (p. ej. `through: 2` y dividir
  el valor entre 2), que sí permite ajustar la proporción a voluntad.
- 2026-11-21 — **Reloj: Brinco pasa a ser un pulpo con cangrejos; Marcianitos y Escuadrón ganan la franja del título.**
  - Brinco: el quokka no convencía a Josu → `Octopus` (rosa, sobre fondo de mar liso `0x0E3A4F` con burbujas). La animación
    del salto son los 6 tentáculos: juntos y estirados al subir, abiertos con las puntas hacia arriba al caer, aplastados
    sobre el apoyo al tocarlo (`pose` = vy normalizada, `squash`), con vaivén. `Quokka` ya no existe.
  - Malos: `Crab` pasea por ~10–22 % de los apoyos firmes a partir de altura 320 (marcador 32). Caerle encima lo aplasta
    (+5 puntos, rebote); tocarlo de lado o desde abajo aturde al pulpo (`hurt`: ojos en X, ya no se apoya y cae).
    Gancho DEBUG nuevo `QW_JUMP_CRABS=1` (cangrejos desde el principio, para capturas).
  - Marcianitos («más arriba, que use más pantalla»): en `WatchArcadeStage`, al jugar se quita el título y el lienzo sube
    20 pt (`titleBand`); el marcador se pinta en el lienzo arriba a la derecha, bajo la hora, con las vidas a su izquierda
    (`drawLives(_:in:width:)`, `ArcadeHUD`). La formación queda justo bajo el botón de volver: más arriba se metería
    debajo de él. Afecta igual a Escuadrón. Primer intento descartado: vidas a la izquierda → las tapaba el botón de volver.
  - Verificado en Watch 42 mm temporal (borrado): capturas de los tres juegos; 61 pasos y 61 dibujados/s sin piloto en
    Brinco y Marcianitos. **Sin verificar:** aplastar un cangrejo (solo revisado en código; el piloto solo llegó a chocar),
    si los cangrejos salen demasiado o demasiado poco, y todo lo de la Corona y el reloj real.
- 2026-11-21 — **Reloj: Brinco también sube a la franja del título.** Mismo arreglo que `WatchArcadeStage` (que ya cubría
  Marcianitos y Escuadrón): jugando, sin título, lienzo 20 pt más arriba (`ArcadeHUD.titleBand`, ahora compartido) y
  marcador pintado en el lienzo bajo la hora. Verificado: build watchOS y captura en Watch 42 mm temporal (borrado).
- 2026-11-21 — **Reloj, Escuadrón: jefe cada 60 s de vuelo.** (Build 30 en TestFlight ANTES de esto: Trocitos dosificado,
  Corona `.low`, pulpo con cangrejos y franja del título en los tres juegos.)
  - `SkyWorld.bossEvery = 60` s sin contar el combate. Aviso «¡JEFE!» 2 s, deja de llegar tráfico, entra un cuatrimotor
    (`drawPlane(engines: 4)`) que se queda arriba (`bossY`) cruzando de lado a lado. Alterna abanico de 3 apuntado y
    ráfaga recta desde los motores de fuera. Vida `60 + 30·n`, cadencia más rápida con cada jefe. Derribarlo: +300 y
    premio seguro (corazón si faltan vidas, si no «P»). Barra de vida encima de él. Gancho DEBUG `QW_BOSS=1` (jefe a los 2 s).
  - De paso: la barra del triple disparo estaba donde ahora va el marcador; baja a debajo de él.
  - Verificado en Watch 42 mm temporal (borrado) con `QW_BOSS=1 QW_DEMO=1`: aviso, combate y derribo en capturas, 61
    dibujados/s. Tras las capturas subí la vida (40+20·n caía en ~7 s con el piloto) y bajé el jefe 8 pt (su barra pisaba
    el marcador): eso último solo está compilado, no capturado. **Sin verificar:** dificultad real del jefe y si 60 s es buen ritmo.
- 2026-11-21 — **Reloj: dos juegos de acción nuevos, Pompas y Goteras** (pedidos como «tipo Pang» y «tipo Oil Panic»;
  mecánica del género, nombres y dibujos propios). Los dos sobre `WatchArcadeStage`; `WatchArcade` gana `.bubbles` y `.leaks`.
  - **Pompas** (`WatchBubblesView.swift`, `BubbleWorld`): pompas que rebotan y se parten grande → 2 medianas → 2 pequeñas;
    el erizo dispara solo un pincho con cuerda (vale toda la cuerda). 3 vidas, pantallas con más pompas y +6 % de velocidad.
  - **Goteras** (`WatchLeaksView.swift`, `LeakWorld`): 4 juntas gotean (la gota crece antes de soltarse, como aviso); cubo de 3
    que se vacía en los bidones de los extremos (2/5/9 puntos según lleve 1/2/3). Gota al suelo o en cubo lleno = vida.
  - Verificado en Watch 42 mm temporal (borrado): capturas en marcha con `QW_DEMO=1` y 61 dibujados/s en los dos. Tras las
    capturas: cubo más alto (el agua casi no se veía) y Pompas algo más fácil (el piloto perdía 2 vidas en 14 s); solo compilado.
    **Sin verificar:** iconos de la portada (quedan fuera de la captura), dificultad real de ambos, Corona y reloj real.
- 2026-11-21 — **Reloj, Escuadrón: tonel con un giro brusco de Corona.** (Build 33 en TestFlight ANTES de esto: jefe, Pompas, Goteras.)
  - `SkyWorld`: se acumula el recorrido reciente de la Corona en un sentido (`swing`, se olvida con `rollMemory` = 0,2 s);
    si supera `rollSwing` = 0,28 del ancho (≈ 1,4 anchos/s sostenidos) el avión da una vuelta sobre su eje (`rollTime` 0,55 s)
    y durante ella no le alcanza nada. Recarga `rollCooldown` 2,5 s. Toque háptico al dispararlo. Pegado a un borde no se
    puede hacer hacia ese lado (la Corona ya no avanza).
  - Gancho DEBUG `QW_ROLL=1` (tonel continuo, para capturas); con `QW_FPS=1` imprime `QWROLL` al dispararse.
  - Verificado en Watch 42 mm temporal (borrado): captura a medio giro; el piloto automático no lo dispara nunca en 20 s
    (no hay disparos accidentales con movimiento normal) y sigue a 61 dibujados/s. **Sin verificar:** que el umbral sea
    alcanzable y cómodo con la Corona real en `.low`; es lo primero a ajustar (`rollSwing`).
- 2026-11-21 — **Reloj: Corona 2,5× menos sensible y con háptica; Goteras ya no se corta en las esquinas.** (Tras probar el build 33 en el reloj.)
  - Josu: con `.low` la Corona «sigue siendo demasiado sensible». `.low` es el mínimo del sistema, así que se alarga el
    recorrido: la Corona va de 0 a `ArcadeHUD.crownSpan` (2,5) y el juego sigue usando 0…1 (`ArcadeHUD.crown(_:)`, un
    `Binding` que escala). Vale para los cinco juegos (`WatchArcadeStage` y Brinco). El 2,5 es a ojo: es LA constante a tocar.
  - Háptica de la Corona: `isHapticFeedbackEnabled: true` en ambos (los clics del sistema al girar). No se añadieron
    toques propios por distancia: `WKInterfaceDevice.play` a ese ritmo se satura.
  - Tonel: `rollSwing` 0,28 → 0,14 para que el gesto físico quede parecido (ahora 1,25× más amplio que antes). Efecto
    secundario: el piloto automático (QW_DEMO) y un arrastre rápido con el dedo sí lo disparan.
  - Goteras: el lienzo llega al borde inferior y los bidones estaban justo en las esquinas redondas. Suelo de 6 a 24 pt del
    fondo y bidones a 15 pt del borde (`barrelInset`). Captura con `simctl io screenshot --mask=black` (así se ve la curva;
    sin máscara la captura es rectangular y el corte no se aprecia): bidones enteros. 61 dibujados/s.
  - **Sin verificar (el simulador no tiene Corona ni háptica):** que 2,5× sea la sensibilidad buena, que los clics hápticos
    se noten/no molesten, y que el tonel salga con comodidad. Pompas/Marcianitos/Escuadrón no se revisaron con máscara.
- 2026-11-21 — **Sabueso: no deja poner «Quizá» donde el sospechoso no puede ir.** (Build 36 en TestFlight ANTES de esto.)
  - `MurdokuGame.toggleCandidate` aplica las mismas reglas que `attemptConfirm`: víctima o mueble que bloquea, casilla ya
    ocupada por alguien colocado, o fila/columna de OTRO sospechoso colocado → aviso + háptica de error, sin anotar (y sin
    gastar un deshacer). Quitar un «quizá» que ya estaba se permite siempre.
  - A propósito NO se tocó: una casilla con × manual sigue admitiendo «quizá» (igual que admite colocar), y los «quizá»
    ya puestos no se borran solos cuando luego se coloca a alguien en esa fila/columna.
  - Verificado: solo build iOS. **Sin verificar:** tocándolo en la app.
- 2026-11-22 — **Trocitos: la pareja coloreada va SEGUIDA en la palabra.** (Build 38 lanzado ANTES de esto: no lo lleva.)
  - Josu lo probó: dos fichas del mismo color que no iban seguidas «me ha despistado mucho» (se leen como «van pegadas»).
    `TrocitosHints.colorGroups`: joyas pares → 1.ª+2.ª ficha, impares → 3.ª+4.ª (antes 1.ª+3.ª / 2.ª+4.ª). Dosis igual
    (3, 4, 5, 6, 7; una por joya). Texto de reglas actualizado (es/en).
  - **Descartado, no volver:** pareja salteada para «no regalar tanto». Si vuelve a parecer fácil, tocar `costs`, no esto.
  - Verificado: `Tests/Trocitos/run.py` (20 comprobaciones) y build iOS. **Sin verificar:** en la app.
- 2026-11-22 — **Reloj: tres juegos nuevos — Tintazo, Caja fuerte y Derrape** (`WatchArcade` `.ink`, `.safe`, `.drift`; ya son 8).
  - `WatchArcadeStage` ganó tres cosas: `ArcadeWorld.tap()` (toque durante la partida; por defecto nada),
    `static var crownWraps` (Corona sin topes, `input` da la vuelta) y `ArcadeEvent.notch` (`WHaptics.notch()` = `.start`).
    Además `begin()` centra la Corona en 0,5 en TODOS los juegos (en Derrape 0,5 = volante recto).
  - **Tintazo** (`WatchInkView.swift`): el pulpo dispara tinta a cangrejos. Corona = ángulo (12°–80°); la fuerza oscila
    sola (115–240, vaivén de 1,7 s; se ve en la línea de puntos) y un toque dispara. Disparos = cangrejos + 2; 10 por
    cangrejo, 5 por disparo sobrante; sin tinta con cangrejos vivos = −1 vida y se repite el nivel. Muro desde el nivel 3,
    repisas desde el 2. Cada nivel se valida con el mismo simulador del disparo (`solution(for:)`): siempre tiene solución.
    **Descartado a propósito:** mantener pulsado para cargar (dedo en pantalla + Corona con la misma mano es incómodo) y
    estructuras que se derrumban (cuerpos rígidos; no luce en 187 pt y acerca demasiado al juego original).
  - **Caja fuerte** (`WatchSafeView.swift`): dial de 40 números, una vuelta por recorrido de Corona. La marca de arriba se
    enciende desde 4 números de distancia y en la muesca da `.notch`; 0,35 s quieto fija el pasador y el siguiente está al
    otro lado (flecha del centro). 30 s, +5…8,5 s por caja; pasadores 3 → 6. La pista visual es obligada: la háptica no
    se puede probar en simulador.
  - **Derrape** (`WatchDriftView.swift`): la Corona es el volante (±43°), no la posición. Carretera que serpentea y se
    estrecha (36 → 24 pt de semiancho), 95 → 190 pt/s, tráfico más lento desde los 6 s. Arcén o coche = −1 vida.
  - Verificado en Watch 42 mm temporal (borrado), con piloto automático: los tres juegan solos, capturas con máscara
    revisadas (nada cortado por las esquinas), ≥ 61 dibujados/s. **Sin verificar:** nada en reloj real — sobre todo
    si el volante se controla sin un «centro» táctil en la Corona (riesgo principal de Derrape; se toca en `maxSteer`),
    si la muesca se distingue al tacto, la dificultad de los tres, y los iconos en la lista (no llegué a verlos).
- 2026-11-23 — **Fuera Trivial (10 en 60) y Cifras del código**: ya no se ofrecían. Borrados `TriviaPuzzle`/`TriviaGame`,
  `NumbersPuzzle`/`NumbersSolver`/`NumbersGame`, `DifferencesPuzzle` (sin uso) y `trivia_questions.json` (y su entrada en el
  .xcodeproj). Se conservan los `case .trivia/.numbers/.ladder` de `PuzzleKind` para decodificar datos antiguos.
- 2026-11-23 — **Reloj: repaso de los ocho juegos tras probar el build 40** (lista de Josu, punto por punto).
  - **Derrape:** «no hay una orientación que coincida con la curva». Causa: el desplazamiento lateral era
    `v·sin(ángulo)·1,5`, así que para seguir una curva el coche tenía que ir MENOS girado que la carretera. Ahora
    `vx = v·tan(ángulo)`: coche paralelo al arcén = sigue la curva. Carretera con pendiente acotada (`maxSlope` 0,5) y
    ondas más largas. Poner el coche recto no era problema (dicho por Josu): el «centro» de la Corona no hace falta.
  - **Brinco:** la dificultad llegaba al máximo en 4500 pt de altura; ahora en 14 000 y con arranque suave; los primeros
    500 pt son solo algas anchas; móviles desde 500, frágiles desde 900, cangrejos desde 700 y menos. La flor/anémona
    del salto largo es ahora una **corriente de agua** (chorro con rayas y flechas que suben). Fondo con rayos y algas.
  - **Caja fuerte, rehecha:** SOLO háptica, sin pista visual (pedido expreso; antes la marca se encendía). Un clic propio
    por número (`ArcadeEvent.detent` = `.click`; clics del sistema apagados con `crownHaptics = false`) y uno más grave
    en la clave (`.notch` = `WKHapticType.start`; si resulta exagerado o no se distingue, cambiarlo en `WHaptics.notch`).
    Se fija TOCANDO la pantalla (antes, quedándose quieto: sin pista visual eso permitía barrer despacio sin notar
    nada); tocar fuera cuesta 3 s. `ticksPerSpan` 40 → 24 para separar los clics. Diseño nuevo: puerta de acero,
    bisel y pomo metálicos, aro dorado de tiempo, pilotos de pasador.
  - **Tintazo:** disparo nuevo. Se MANTIENE el dedo para cargar (1,5 s de mínimo a máximo; barra y trayectoria que
    crece) y se suelta para disparar; apuntando hay una flecha fija. `ArcadeWorld.usesPress`/`press(_:)` en el escenario.
    Corrige mi descarte del 22: cargar va después de apuntar, no a la vez. Fondo marino, rocas con musgo, cartel de nivel.
  - **Marcianitos:** 7 formaciones que rotan por oleada (`AlienWorld.shapes`) y 3 vaivenes; blindados de 2 impactos
    desde la 2.ª oleada y de 3 desde la 4.ª (casco gris/dorado). Fondo con nebulosa, planeta y estrellas en dos capas.
  - **Escuadrón:** pantallas = zonas. Cada jefe derribado cambia de zona (mar → desierto → bosque → ciudad → …) con
    suelo y decorado propios y cartel «ZONA n». Cañones en tierra (`Turret`, 2 impactos, 30 puntos, disparan apuntando).
    Gancho DEBUG `QW_ZONE=n`.
  - **Goteras:** sótano (ladrillo, ventanuco con luz, estante, baldosas). **Pompas:** prado al atardecer.
  - De paso, esquinas redondas: nave de Marcianitos, avión de Escuadrón y erizo/suelo de Pompas suben y se meten hacia
    dentro, como se hizo con Goteras. El fondo de la franja de la hora es ahora un color liso igual al borde del dibujo.
  - Verificado en Watch 42 mm temporal (borrado): los ocho con piloto automático, ≥ 61 dibujados/s, capturas con máscara
    de todos (las cuatro zonas de Escuadrón con `QW_ZONE`). **Sin verificar:** el cambio de zona al derribar un jefe (el
    piloto murió antes; solo se vio cada zona por separado), TODA la háptica de Caja fuerte (es el juego entero),
    cargar/soltar con el dedo real, el volante con la Corona real, y la dificultad de todo. El piloto de Pompas pierde
    en ~10 s: no sé si es el piloto o que al subir el suelo quedó más difícil.
- 2026-11-24 — **Reloj: los nueve juegos de acción a pantalla completa, y juego nuevo Torreta.**
  - Pantalla completa: `.ignoresSafeArea()` en `WatchArcadeStage` y Brinco (el lienzo mide la pantalla entera, 187×223 en
    42 mm, y ya no cambia de tamaño al empezar); jugando se oculta la barra (`.toolbar(.hidden, for: .navigationBar)`):
    sin título ni botón de volver, que reaparece en la pantalla de inicio y en la de fin. Desaparece el truco
    `.padding(.top, -titleBand)`. **La hora del sistema NO se puede quitar** (medido en captura: sigue arriba a la derecha
    con la barra oculta), así que la fila de arriba es marcador + vidas a la izquierda (`ArcadeHUD.left/y`) y hora a la
    derecha; lo anclado arriba empieza en `ArcadeHUD.top` (24): formación de Marcianitos, tubería de Goteras, jefe de
    Escuadrón, dial de Caja fuerte (algo más pequeño y más bajo). Fuera los fundidos superiores de Escuadrón y Derrape.
    Sin título tampoco en inicio/fin (el nombre pisaba el dibujo).
  - **Torreta** (`WatchTurretView.swift`, `.turret`; pedido como «tipo Dome Keeper pero más simple»; solo la idea de la
    cúpula que se defiende, sin minería): cúpula con cañón en el centro del suelo, la Corona gira el cañón (±78°, 0,5 =
    arriba) y dispara solo. Roca (1), roca grande (3, suelta dos pequeñas), esquirla rápida (nivel 3+); entran por arriba y,
    desde el nivel 2, por los lados; todo va a por la cúpula (3 golpes). Cápsula «×2» = cañón doble 8 s. Nivel cada 25 s.
    Gancho DEBUG `QW_GAME=turret`, `QW_LEVEL=n`.
  - Verificado en Watch 42 mm temporal (borrado): capturas con máscara de los nueve jugando y de la pantalla de inicio,
    ≥ 60 dibujados/s en todos, build iOS con el Watch embebido. **Sin verificar:** salir a mitad de partida sin botón de
    volver (¿funciona el gesto de borde con la barra oculta? En Tintazo el arrastre es del juego; si no, solo queda
    perder o pulsar la Corona), tamaños de reloj distintos de 42 mm, la dificultad de Torreta (el piloto apunta perfecto,
    no dice nada) y si ±78° en 2,5 vueltas de Corona se maneja bien.
- 2026-11-24 — **Reloj, Torreta: ciclo día/noche y meteorología** (build 46 en TestFlight ANTES de esto: no lo lleva).
  - Ciclo completo cada `TurretWorld.dayLength` = 96 s (empieza a media tarde, `day` 0,7): cielo interpolado entre cuatro
    paletas (`WatchTurret.sky`: medianoche, amanecer, mediodía, atardecer), sol y luna que cruzan, estrellas solo de noche,
    sierra y suelo que se aclaran de día. Tiempo: despejado, nubes, lluvia, tormenta (rayos con destello) y nieve (cuaja en
    suelo y sierra); cambia cada 14–22 s con fundido de 3 s. **Solo decorado: no toca la física** (decisión mía; el viento
    que desvía meteoritos sería el siguiente paso si Josu lo pide). Disparos con borde oscuro para verse sobre cielo claro.
  - Ganchos DEBUG: `QW_DAY=0…1` (hora inicial) y `QW_WX=clear|cloudy|rain|storm|snow` (tiempo fijo 60 s).
  - Verificado en Watch 42 mm temporal (borrado): capturas de mediodía, amanecer, día nublado, tormenta, lluvia al
    atardecer y nieve de noche; 58–65 dibujados/s con lluvia y nieve. **Sin verificar:** un rayo en captura (no coincidió),
    el fundido entre tiempos y el ciclo entero seguido (solo momentos sueltos), y que de día/nieve se sigan viendo bien
    los meteoritos en el reloj real.
- 2026-11-24 — **Reloj: botón de salir durante la partida** (build 48 lanzado ANTES de esto: no lo lleva).
  - Josu, tras el build 46: «¿cómo salgo de los juegos al menú?». Con la barra oculta solo se podía salir perdiendo.
    `ArcadeHUD.ExitButton` (en `WatchArcadeStage` y Brinco, solo jugando): cápsula de cristal líquido transparente
    (`.glassEffect(.clear.interactive(), in: .capsule)`), 28×19 pt, arriba a la izquierda a la altura de la hora; llama a
    `dismiss()`. Pedido expreso de Josu en forma y sitio. El marcador se corre a `ArcadeHUD.left` = 46; fila en `y` = 20 y
    `top` = 28 para alinear con la hora.
  - Verificado en Watch 42 mm temporal (borrado): capturas de seis juegos y 61 dibujados/s con el cristal encima del
    lienzo. **Sin verificar:** tocarlo (simulador headless): que `dismiss()` vuelva a la lista y que en Tintazo (arrastre
    con distancia 0 en todo el lienzo) el botón gane el toque.
- 2026-11-24 — **Preparación del TestFlight público: icono nuevo y nombre «Kuizzy».** Icono de Josu (tres fichas y una K
  sobre azul marino) en `AppIcon-1024.png` de iOS y del reloj (el original era JPG 1254 px; pasado a PNG 1024 sin alfa
  con `sips`). `CFBundleDisplayName` «Quizzy» → «Kuizzy» en los dos targets y título de la lista del reloj. Josu escribió
  «Kuizi»; preguntado, se queda «Kuizzy» (como en App Store Connect y en los textos de compartir).
  - Verificado: build de iOS (con el reloj embebido) en verde; los dos `Info.plist` dicen «Kuizzy»; el catálogo genera
    los iconos. NO verificado: cómo queda el icono en la pantalla de inicio ni recortado en círculo en el reloj.
  - **App Store Connect (todo por API con `asc`):** contacto de revisión beta copiado del de Kaffa (pedido de Josu);
    descripción beta y correo de feedback en es-ES y en-US; grupo externo «Público»
    (`1e2f76f9-b4e3-4dc8-9517-71deda8b922a`) con enlace público sin límite: https://testflight.apple.com/join/He4bC3VS.
    Run del workflow externo → **build 51** (`dcd2dc8`, `APP_STORE_ELIGIBLE`, VALID), con notas «Qué probar» en los dos
    idiomas, añadido al grupo y **enviado a revisión beta** (`WAITING_FOR_REVIEW`, 2026-11-24). El enlace no deja instalar
    hasta que Apple lo apruebe. Duplicar un workflow por API no copia post-acciones, y aun así la archive sube sola.
  - Builds siguientes para el público: lanzar "External TestFlight Build" (no el interno) y añadir el build al grupo
    «Público» (`asc builds add-groups --build-id … --group … --submit --confirm`); solo el primero de cada versión pasa
    revisión completa.
- 2026-11-25 — **TestFlight público aprobado; límite de 100 testers; Escuadrón llega al iPhone.**
  - Build 51 `APPROVED` por Apple y en pruebas externas. Enlace público limitado a 100 (`asc testflight groups edit
    --public-link-limit-enabled --public-link-limit 100`). Ojo: un build del workflow externo NO llega solo a los testers
    internos (quedó `READY_FOR_BETA_TESTING` aunque «Internal» tenga acceso a todos); hay que añadirlo también a
    «Internal» (`d7f61299-8ca1-465a-b172-b4f1a36b0b12`) con `asc builds add-groups`.
  - **Escuadrón en iPhone/iPad** (`Quizzy/Games/SquadronGame.swift`; pedido: «un juego de aviones para el iPhone»). NO es
    una copia: `SkyWorld` es el mismo motor del reloj; `QuizzyWatch/WatchArcade.swift` y `WatchPlanesView.swift` entran
    también en el target de iOS (`project.yml`), con `WatchArcadeStage` y `WatchPlanesView` bajo `#if os(watchOS)`.
    `SkyWorld` gana opciones que en el reloj quedan en su valor de siempre: `free2D`/`inputY` (el avión sube y baja),
    `topInset`/`bottomInset`, `swingRolls` + `requestRoll()`, `drawsHUD`, `showsBanners`, `spawnScale`. El suelo reparte
    motas/rayas según el tamaño del campo (en el reloj da lo mismo que antes).
  - iPhone: campo lógico de 200 pt de ancho escalado a la pantalla (≈2×; 200×433 en un iPhone 18 Pro), limitado a 320 de
    ancho y centrado en apaisado/iPad. Arrastre RELATIVO en los dos ejes (el dedo no tapa el avión), toque corto = tonel
    (misma recarga de 2,5 s), disparo automático. Pantalla completa sin barra; botones de cristal (salir, pausa);
    pausa automática al salir de la app; enemigos 1,4× más seguidos que en el reloj (`spawnScale` 0,7: el campo es el
    doble de alto y quedaba vacío). Récord en `arcade.planes.best`. No es `PuzzleKind`: sección «Arcade» al final de la
    portada (`PZArcadeCard`, `arcadeOpen`). Ganchos DEBUG: `NR_GAME=planes`, `NR_DEMO=1` (piloto), y los `QW_*` del motor.
  - Verificado en simulador (iPhone 18 Pro): builds de iOS y del reloj; capturas de inicio, partida, jefe, ciudad y fin
    de partida; 61 dibujados/s. **Sin verificar:** tocar (simulador headless): el arrastre, el tonel con toque, pausa y
    salir; la tarjeta «Arcade» en la portada (queda bajo el pliegue, no se pudo capturar); apaisado e iPad (solo
    razonado); la dificultad (el piloto solo se mueve de lado); y que el reloj siga idéntico (solo compilado, no capturado).
- 2026-11-25 (2) — **Build 55 en TestFlight público; en Escuadrón de iPhone el avión vuela por delante del dedo.**
  - Build 55 (workflow externo, `815b3f0`): añadido a «Internal» y «Público» con `--submit`; quedó `IN_BETA_TESTING`
    externo al momento, sin esperar revisión (misma versión que el 51 ya aprobado).
  - Josu, jugando en el iPhone: el dedo tapaba el avión. Hipótesis descartada: «el arrastre relativo basta para que no
    lo tape» — en la práctica se apoya el dedo encima del avión y ahí se queda. Ahora el control es ABSOLUTO con
    adelanto: el avión va a 76 pt de pantalla por encima del dedo (`SquadronGame.lead`, `follow(_:dt:)`), persiguiendo
    ese punto a 2000 pt/s como mucho (no se teletransporta al apoyar el dedo). El seguimiento solo empieza si el dedo
    se ha movido ≥ 10 pt o lleva > 0,18 s apoyado, para que el toque corto del tonel no mueva el avión.
  - Verificado: solo que compila en iOS. **Sin verificar:** todo lo táctil (simulador headless): que 76 pt sea el
    adelanto cómodo, que el tonel no arrastre el avión, y el fondo de la franja (con el dedo en el borde inferior el
    avión se queda unos 8 pt por encima de su límite bajo). El reloj no se toca (el cambio está solo en `SquadronGame`).
- 2026-11-26 — **Escuadrón: cuatro jefes distintos y mejoras temporales; Marcianitos: menos cadencia y las mismas mejoras.**
  - **Jefes** (`SkyWorld.BossKind`, uno por zona): acorazado (mar; lento, dos torres que apuntan + abanico de 5),
    tanque (desierto; a tirones, obús rápido apuntado + metralla en semicírculo cada 3), helicóptero (bosque; rápido,
    sube y baja, ráfagas de 3 + dos cohetes rectos) y el cuatrimotor de siempre (ciudad). Cada uno con su silueta
    (`drawBoss`), su caja de impacto (`BossKind.hit`) y su media anchura para el vaivén. Josu: «el avión que vaya en la
    misma dirección que tú, ahora vuela para atrás» → los jefes que vuelan (avión y helicóptero) se dibujan MORRO
    ARRIBA. En el mar no salen islas nuevas con el acorazado en pantalla.
  - **Mejoras temporales** (`ArcadeBoost` + `ArcadeBoosts` en `WatchArcade.swift`, compartidas por los dos juegos):
    R cadencia, 2 disparo doble, V dos disparos más en uve, E (W en inglés) dos escoltas a los lados que disparan.
    10 s cada una, acumulables; una barrita por mejora bajo el marcador. La ficha que cae prefiere una mejora que no
    esté activa. Sustituyen a la «P» de Escuadrón (`power` ya no existe).
  - **Escuadrón**: el disparo base pasa de doble a UNO (0,2 s) para que «doble» sea mejora; por eso la vida del jefe
    baja de 60+30n a 50+25n. Los bombarderos sueltan ficha el 55 % de las veces (antes 40 %).
  - **Marcianitos** (solo reloj): cadencia base de 0,3 s a 0,5 s (pedido: «reduce la cadencia de tiro»), sin tope de
    disparos en pantalla; los marcianos sueltan ficha (5 % en formación, 25 % cazados en picado, máx. 2 a la vez).
  - Gancho de capturas nuevo: `QW_BOOST=1` (todas las mejoras al empezar). El jefe se elige con `QW_ZONE=n`.
  - Verificado: builds de iOS y reloj; capturas en iPhone 18 Pro de los cuatro jefes y de las mejoras, y en un Apple
    Watch temporal (creado y BORRADO al acabar) de Marcianitos con mejoras y del tanque. **Sin verificar:** nada
    jugado a mano: la dificultad de cada jefe y el equilibrio de las mejoras (con las cuatro a la vez un jefe cae en
    pocos segundos); el acorazado solo se vio en blanco (captura durante el destello de impacto), sus colores no.
- 2026-11-26 (2) — **Escuadrón: zona de alta montaña con picos y desfiladero, lanchas y submarinos, trenes y jefe-tren.**
  - **Zona 5, ALTA MONTAÑA** (`zoneCount` 5): suelo nevado; decorado que NO parece monte (lagos helados, abetos) para
    que todo lo que parezca un pico sea obstáculo. `Peak`: pico nevado, chocar quita una vida. `Gorge`: desfiladero de
    380–520 pt con dos paredes y un pasillo sinuoso de 72 pt (`gorgeHalf` 36) que se cierra y se abre poco a poco;
    tocar la pared quita una vida. Cartel «DESFILADERO». El TONEL NO evita el terreno (sí balas y aviones). No salen
    picos, cañones ni decorado en la boca del desfiladero, ni desfiladero si no le da tiempo a acabar antes del jefe.
  - **Mar**: `Vessel` — lancha (cruza de lado a lado, dispara apuntando, 3 impactos, 40 puntos) y submarino (ciclo de
    5 s: 2 sumergido, 3 emergido; solo emergido se le puede dar y dispara un abanico de 3; 60 puntos).
  - **Desierto**: `Train` — locomotora (4 impactos, 50 puntos, puede soltar mejora) + 4 vagones (2 impactos, 20
    puntos; dos llevan cañón) por una vía horizontal o en diagonal (0, ±24°, ±40°), entrando por cualquier lado.
  - **Jefes por zona** (`BossKind.forZone`): mar acorazado, desierto TREN, bosque tanque, ciudad cuatrimotor, montaña
    helicóptero. El tren va por una vía vertical delante del jugador (mismo sentido); cada vagón tiene su vida y
    dispara el ÚLTIMO que queda (cisterna: cohetes rectos; cañón: apuntado; mercancías: mortero en abanico;
    locomotora sola: se desata). El vagón roto se queda atrás como chatarra (`Wreck`). Helicóptero algo más lento y
    con caja de impacto mayor (en el test tardaba 150 s en caer en el iPhone).
  - **Test nuevo**: `python3 Tests/Squadron/run.py` (28 comprobaciones). Compila el motor para macOS con sustitutos
    (`stubs.swift`) y juega partidas simuladas con el piloto automático, en tamaño de reloj y de iPhone: cada zona
    saca su jefe y se le derriba, la montaña se pasa sin estrellarse (≤ 3 choques en 330 s), y una partida larga
    recorre todas las zonas dibujando cada 20 fotogramas (`ImageRenderer`). Ganchos nuevos: `QW_GOD=1` (los golpes se
    cuentan pero no quitan vida), `QW_GORGE=1` (desfiladero al empezar), `QW_TRACE=1` (traza de choques con picos).
  - Iterado hasta verde: el piloto chocaba con los picos porque volvía encima del que aún no había acabado de pasar
    (fallo del piloto, no del terreno) y se centraba tarde en el desfiladero; el fondo del desfiladero acababa en un
    corte recto (ahora es un degradado).
  - Verificado: test 28/28, builds de iOS y reloj, capturas en iPhone 18 Pro (picos, desfiladero, lancha, submarino,
    tren en diagonal, jefe-tren con un vagón roto) y en un Apple Watch temporal (creado y borrado). **Sin verificar:**
    nada jugado a mano. La dificultad real del desfiladero con el dedo y, sobre todo, con la Corona; si los picos se
    distinguen bien de un vistazo; el equilibrio de lanchas/submarinos/trenes sumados al tráfico de antes.
- 2026-11-27 — **Decoder (iPhone): aparato nuevo de diseño propio, «radio de espía».**
  - Josu: «es molón pero así no lo puedo sacar, es una copiada literal». Causa: el aparato estaba MEDIDO sobre la foto
    de un producto real (cuerpo verde lima, asa negra con dos antenas inclinadas, mando naranja estriado, contador
    rojo, banda negra más ancha que el cuerpo). Decisión de Josu: cambiar SOLO el aspecto, las reglas se quedan.
  - Ahora (`DecoderGameView.swift`, solo dibujo; lógica, gestos, hápticos, HDR, accesibilidad e identificadores
    intactos): caja de acero gris con tornillos; tapa con asa de cuero, antena telescópica y dos lámparas redondas de
    modo (ámbar = Diario/Práctica, azul = Infinito); teclas → VÁLVULAS redondas con un piloto debajo (la pista);
    pilotos 2×2 → medidor de señal de 4 barras; banda → dial de frecuencias crema DENTRO de la caja («DECODER ·
    Kuizzy»); contador ámbar en ventanilla ovalada; pulsador de pista redondo; mando → dial negro moleteado con faldón
    crema. Textos de reglas y de VoiceOver actualizados (lámparas, válvulas, medidor, dial).
  - NO tocado: las reglas (siguen siendo las del clásico de código de colores; Josu eligió no cambiarlas, aunque
    marcó «pista por posición rotatoria» como giro preferido si algún día se cambian) y el Decoder del reloj
    (`WatchDecoderView.swift`, que ya tenía dibujo propio de barras).
  - Verificado: build iOS y reloj, `Tests/Decoder/run.py`, captura en iPhone 18 Pro a media partida (modo oscuro).
    **Sin verificar:** modo claro, la solución en el dial al perder (el fixture `lose` no se aplicó sobre la partida
    guardada), el selector de nivel de Infinito, «Diferenciar sin color» y cualquier cosa tocando.

- 2026-11-28 — **Reloj: Derrape rehecho** (Josu: «el juego de carreras es un poco meh… dale una vuelta»). Diagnóstico mío: solo
  había que no chocar; nada que buscar. La física del volante NO se ha tocado (ajustada con Josu el 2026-11-23).
  - Nuevo (`WatchDriftView.swift`): **etapas** de 4000 pt con meta de cuadros, +15·n puntos y una vida de vuelta; cada una
    cambia el paisaje (campo, desierto, nieve, noche con faros y farolas). **Monedas** en hileras de 6: la hilera entera sube
    el multiplicador (×1…×5), que se pierde al chocar o al pisar una **mancha** (aceite/hielo; no mata). **Adelantar rozando**
    (< 17,5 pt) da 4·mult en vez de 1·mult. **Turbo** (ficha con rayo, 3,5 s, ×1,45): se lleva coches y conos; el arcén sigue
    matando. Tráfico: coche, **camión** (desde la etapa 2) y **furgoneta que cambia de carril** con intermitente (desde la 3).
    **Obras**: tres conos en diagonal que cierran un lado.
  - Reglas de justicia: lo que mata se reparte por «punto de encuentro» con el jugador (`meetOK`, ≥ 170 pt de avance entre
    dos); los rivales nunca salen en el centro; los rivales siguen la curva (dibujo girado y choque con `lateral(_:)`).
  - **Hipótesis descartadas con el test:** con 108 pt de separación el piloto chocaba cada 13 s (rivales alternos = zigzag
    imposible); los camiones «chocaban a 19 pt de distancia» porque se medían con el centro de la carretera de SU distancia y
    no la del jugador (en curva hay hasta 11 pt de diferencia).
  - `Tests/Drift/run.py` (18 comprobaciones; con una carpeta como argumento guarda capturas): 24 min de piloto por tamaño con
    0–1 choques. Hooks DEBUG: `QW_STAGE=n` (empieza en esa etapa), `QW_GOD=1`.
  - Verificado: tests, build del reloj, capturas en Watch 46 mm temporal (borrado) de campo, nieve y noche con piloto.
    **Sin verificar:** nada en reloj real ni con la Corona — sobre todo la dificultad para una persona (el piloto no muere
    nunca; la velocidad tope llega a los 43 s y a partir de ahí no aprieta más), si la noche se ve bien en la pantalla real,
    y el desierto en simulador (solo en el render del test).
- 2026-11-29 — **Palabro (iPhone): las verdes ya no se ponen solas.** Josu: «las letras que ya están verdes, no me obligues a
  usarlas». Antes (desde el primer commit) cada fila nueva empezaba con las verdes puestas, el cursor las saltaba y el borrado
  no podía quitarlas. Ahora se escribe libre (5 letras cualesquiera); la verde conocida se ve en gris claro en su casilla
  vacía como recordatorio y no se envía. Hook DEBUG para capturas: `NR_WORDLE_FIXTURE=1` (+ `NR_WORDLE_TYPE=…`).
  El Palabro del reloj nunca lo hizo (entrada de texto del sistema). Verificado: build iOS y captura con «PA» escrito
  sobre la casilla de una V verde. **Sin verificar:** teclado físico de iPad y VoiceOver de la casilla con la sugerencia.
  - De paso: `Tests/GamesLanguage` reventaba (SIGTRAP) desde el cambio de nombres del 2026-11-18/20 porque aún esperaba los
    títulos ingleses «Quartiles/Wordle/Murdle/Murdoku». Actualizado a Snippets/Palabro/Elemental/Sleuth; vuelve a pasar.
    Para ver qué `precondition` falla: compilar con `-Onone` (con `-O` el mensaje desaparece).
- 2026-11-29 — **Goteras (reloj): el fontanero va por puestos.** Josu: «hay que ir muy fino con la posición». Antes la Corona lo
  movía en continuo y el cubo recogía a ±11 pt de la junta. Ahora hay 6 puestos (bidón, 4 juntas, bidón): la Corona elige el
  puesto (con histéresis de 0,12 de puesto para que no baile en la frontera) y el fontanero se desliza solo (560 pt/s) hasta
  quedar justo debajo; margen de recogida 14 pt. Ritmo de las gotas sin tocar. `Tests/Leaks/run.py` (14 comprobaciones:
  colocación exacta en cada puesto en 41 y 49 mm, y 24 min de piloto sin perder gotas). **Sin verificar:** en reloj real —
  sobre todo cómo se siente que los clics de la Corona (del sistema) no coincidan con los cambios de puesto, y si ahora es
  demasiado fácil (el piloto no pierde ninguna; antes de esto no se midió).
- 2026-11-30 — **Juego nuevo: Flechazo (iPhone y reloj)**, pedido como «el juego arrow puzzle». Mecánica del género «arrow
  escape» (no copia de ninguna app concreta): flechas con forma de línea con codos; tocar una la lanza por su punta y sale
  entera si el camino hasta el borde está libre; si no, choca (la que estorba se enciende en rojo), vuelve y suma 5 s. Hay que
  vaciar el tablero. Nombre ES «Flechazo», EN «Fly Out»; dibujo propio. `PuzzleKind.arrows` (diario, semilla con sal 281,
  sin idioma como el laberinto: id `arrows-<seed>` igual en ES y EN). Ahora son **12** juegos en el catálogo: el día completo
  exige uno más.
  - Ficheros: `ArrowsModel.swift` (reglas y generador, sin UI) y `ArrowsBoard.swift` (dibujo, animaciones, toque), los dos
    compartidos con el reloj (`project.yml`); `ArrowsGame.swift` (iPhone, 9×12, flechas de hasta 8 casillas, pista = una
    flecha libre parpadeando) y `WatchArrowsView.swift` (reloj, 6×6, hasta 5; id «w-arrows-»). Progreso en
    `PuzzleProgress.found`: índices de las que salieron y una «x» por choque.
  - Generador con solución garantizada: cada flecha se coloca solo apuntando a un camino libre en ese momento; sacarlas en
    orden inverso siempre funciona. Además sacar una flecha nunca empeora el tablero (no hay callejones). Dificultad: punta
    hacia el camino más largo y casi nunca pegada al borde mirando fuera. Medido: ~80 % del tablero cubierto, ~31 % (iPhone)
    y ~36 % (reloj) de flechas libres al empezar (antes de esos dos ajustes, 50 %).
  - `Tests/Arrows/run.py` (12 comprobaciones, 300 tableros por tamaño). `Tests/GamesLanguage` actualizado a 12 juegos.
    Hooks DEBUG: `NR_GAME=arrows`, `NR_ARROWS_LEFT=n` (deja n flechas), `QW_GAME=arrows`.
  - Verificado: tests, builds, capturas en iPhone 18 Pro y en Watch 46 mm temporal (borrado). En el reloj 6×7 dejaba casillas
    de 20 pt: pasado a 6×6 usando también la franja de abajo. **Sin verificar:** nada tocando (simulador sin toque): ni la
    animación de salida y choque en marcha (solo el código), ni la puntería en el reloj real (toca la flecha más cercana a
    menos de 0,75 casillas), la hoja de resultado, la pista, VoiceOver ni el modo claro.- 2026-11-30 — **Monetización: «Kuizzy completo», pago único** (decisión de Josu tras hablarlo: gratis los diarios, el
  resto de pago; arcades 1 al día; Elemental y Sabueso intercalados). Descartado antes, con Josu: «4 juegos aleatorios al día»
  (castiga al enganchado y rompe la racha) y el tope por número de juegos (al enganchado a uno o dos no le empuja a pagar).
  - Gratis: el diario de cada juego; de los dos misterios solo uno al día (Elemental días pares, Sabueso impares, por
    `PuzzleSeed.dayIndex`); un arcade del reloj al día (rota, el mismo para todos; va primero y pone «Gratis hoy»); en el
    iPhone Escuadrón es el único arcade y queda gratis. De pago: los dos misterios cada día, «Jugar otro»/«Generar otro»
    (resultado, menú de tarjeta, botón +, «Siguiente caso» de Sabueso, «Jugar otro» del reloj), Decoder Infinito y el resto de arcades.
  - Código: `Quizzy/Support/KuizzyPass.swift` (compartido con el reloj): `FreeTier` = reglas puras + caché
    `kuizzy.pass.unlocked` en `UserDefaults.standard`; `KuizzyPass` = StoreKit 2 (producto no consumible
    `com.maromeapps.quizzies.full`, `Transaction.updates`, `currentEntitlements`, compra, `AppStore.sync`). Pantallas de venta:
    `Quizzy/App/KuizzyPaywall.swift` (sale con el motivo concreto) y `QuizzyWatch/WatchPassView.swift`; entrada en Ajustes.
    `PuzzleProgress.todaysKinds` (contador «x de n», racha, «Siguiente», tarjeta destacada) excluye el misterio con candado:
    sin pagar el día son 11 (ES) / 10 (EN). La tarjeta del misterio bloqueado se ve con candado y abre la venta.
  - Compra local en Xcode: `StoreKit/Kuizzy.storekit` (1,99, sin En familia, igual que ASC) enlazado en el scheme `Quizzy` (Run).
    Ganchos DEBUG: `NR_PASS=0|1` / `QW_PASS=0|1` fuerzan sin pagar/pagado; `NR_PAYWALL=1` abre la venta al arrancar.
  - Test nuevo `python3 Tests/FreeTier/run.py` (alternancia, lista del día, rotación de arcades). `Tests/GamesLanguage`
    incluye `FreeTier` y comprueba 10 sin pagar / 11 pagando en inglés.
  - **Producto en App Store Connect (creado por API el 2026-11-30, mismo día):** IAP `6840964474`, no consumible,
    `com.maromeapps.quizzies.full`, **1,99 €** (base España; Apple calcula el resto; neto estimado 1,39 €), en los 175
    territorios + nuevos, SIN «En familia» (no se puede quitar después; decisión mía, se puede activar en la web), textos
    es-ES/en-US (máx. 55 caracteres de descripción), nota y captura de revisión → `READY_TO_SUBMIT`. Se revisa junto con la
    primera versión que se envíe a la App Store (hay que añadirlo a ese envío). `asc iap setup` falla en la localización
    (usa la API v1): crear versión con `asc iap versions create` y luego `asc iap versions localizations create`.
    El build 73 (TestFlight interno) ya lleva el código. Sin comprobar: acuerdo de apps de pago firmado (no se ve por la API).
  - Verificado: builds iOS y reloj, tests FreeTier/GamesLanguage/Decoder/Arrows/Trocitos, capturas en iPhone 18 Pro de la
    venta (sin pagar) y del hub sin pagar («0 de 11») y pagado («0 de 12»). **Sin verificar:** una compra real o de sandbox
    (no hay producto), que la compra del iPhone llegue al reloj, la tarjeta con candado (queda bajo el pliegue, sin captura),
    la lista de arcades del reloj con candados (no capturada) y nada tocando.
- 2026-11-30 — **Build 75 en TestFlight público** (workflow externo, `5bf527e`, con Kuizzy completo): añadido a «Internal» y
  «Público» con `--submit`; `APPROVED` e `IN_BETA_TESTING` externo al momento (misma versión 0.1.1 ya aprobada). Los testers
  externos ya ven candados; la compra en sandbox depende del acuerdo de apps de pago (sin comprobar).
- 2026-12-01 — Notas «Qué probar» (ES/EN) puestas en el build 75 (`asc builds test-notes update`): qué es gratis, qué
  desbloquea Kuizzy completo, probar compra (sandbox, no cobra), candados fuera en iPhone y reloj, «Restaurar compras».
- 2026-12-01 — **Distribución: solo EE. UU. y países de habla hispana** (dicho por Josu). El IAP `6840964474` pasado de 175
  territorios a 19: USA, ESP, MEX, ARG, COL, CHL, PER, VEN, ECU, GTM, BOL, DOM, HND, PRY, SLV, NIC, CRI, PAN, URY; sin
  territorios nuevos automáticos (Cuba y Guinea Ecuatorial no están en la App Store; Puerto Rico va dentro de USA).
  **La app aún no tiene disponibilidad configurada** en ASC (`asc pricing availability view` → «no availability
  configured»): hay que crearla con esos mismos 19 antes de enviar a la App Store.
- 2026-12-01 — **Flechazo sin fin** (pedido de Josu: «más complejo, e infinito, niveles infinitos, hasta que el usuario haga
  3 fallos»). El diario (y «Jugar otro») es ahora una partida sin fin: niveles cada vez más grandes y enrevesados, todos
  sacados de la semilla de la partida (el diario es igual para todos); 3 vidas para toda la partida, cada choque quita una
  (ya no suma tiempo). Puntuación = niveles superados; récord por dispositivo (`arrows.endless.best[.watch]` en
  `PuzzleProgress.defaults`). Se marca hecho al perder la última vida. Sin reloj ni `recordTime` (el tiempo ya no compara).
  - Modelo (`ArrowsModel.swift`): `ArrowsEndless` (tamaños: iPhone 5×6 → 10×13 en el nivel 9; reloj 4×4 → 6×6 en el 4;
    `edge` 0→1 hasta el nivel 12 evita puntas cerca del borde; se elige entre hasta 5 (iPhone) / 6 (reloj) candidatos el
    de más rondas y menos libres), `ArrowsSession` (nivel, choques, flechas fuera del nivel actual; se guarda en `found`
    como `["L<n>", "c<k>", índices…]`; el formato antiguo sin «L» empieza de cero). `ArrowPuzzle.seed`, `depth()`
    (rondas sacando todas las libres a la vez) y `freeAtStart()`. Id del nivel 1 = el de siempre (`arrows-<seed>`,
    `w-arrows-<seed>`); los demás `-L<n>` (no se guardan por separado).
  - Medido (40 partidas): rondas iPhone 3,4 (N1) → 7,5 (N9+), libres al empezar 40 % → 22 %; reloj 2,6 → 5,3,
    47 % → 21 %. Generar un nivel: ≤ 43 ms en el Mac con -O (sin medir en iPhone/reloj reales).
  - Pista: una por nivel, sin coste (antes +2 min). Ganchos DEBUG nuevos: `NR_ARROWS_LEVEL=n` (además de `NR_ARROWS_LEFT`).
    Ojo: `NR_GAME` abre el juego cuando acaba de generar todos los diarios (~20 s en simulador).
  - Hub: subtítulo «Sin fin · 3 vidas», «En curso · nivel N», «Hecho · récord N niveles». Reglas y descripción nuevas.
  - `Tests/Arrows/run.py`: 26 comprobaciones (14 nuevas: niveles 1…14 se vacían, ids, la dificultad sube, tiempo de
    generación, sesión guardar/recuperar/3 choques/formato antiguo).
  - Verificado: tests (todos), builds iOS y reloj, capturas en iPhone 18 Pro del nivel 1 (5×6, 10 flechas) y del 10
    (10×13, 29 flechas). **Sin verificar:** nada tocando: ni el paso de nivel en marcha (aviso, animación), ni perder las
    3 vidas y la hoja de resultado, ni el reloj (no hay simulador de reloj; solo compila), ni VoiceOver.
- 2026-12-01 — **Goteras (reloj): la Corona va por pasos, un clic = un puesto.** Josu, tras probar el arreglo del 29/11: «ha ido a
  peor; es muy fácil pasarse y acabar en el siguiente». Causa (por lectura, no medida en el reloj): los 6 puestos se repartían
  en la Corona continua (≈0,4 de recorrido cada uno, histéresis de solo 0,12), la Corona sigue girando por inercia al soltarla y
  los clics del sistema no coincidían con los cambios de puesto. Arreglo: `ArcadeWorld.crownSteps` (nuevo, `nil` por defecto
  = continuo como siempre); con valor, `WatchArcadeStage` usa `digitalCrownRotation(... through: n-1, by: 1)` (como Decoder) y
  `input` llega como k/(n-1). Goteras pone 6: cada clic del sistema es un puesto. Arrastrar con el dedo sigue siendo continuo
  (histéresis: cambia a 0,62 de puesto). Los demás arcades, sin cambios.
  - `Tests/Leaks/run.py`: 32 comprobaciones (clic k → puesto k, arrastre, histéresis, 24 min de piloto: 0 y 3 gotas perdidas).
  - Verificado: tests y build iOS con el reloj embebido. **Sin verificar:** en el reloj real, que un clic por puesto se sienta
    bien (si cuesta demasiado girar, la alternativa es menos detentes por vuelta, no volver a continuo) y la dificultad.
- 2026-12-01 — **Versión 1.0 preparada para revisión en la App Store (SIN enviar).** Pedido de Josu: «prepararlo todo para mandar
  la app a review».
  - `MARKETING_VERSION` 0.1.1 → **1.0** (la ficha de ASC es 1.0 y la build tiene que coincidir). Build **80** (workflow
    «External TestFlight Build», `52d859a`, VALID) asociada a la versión 1.0. Lleva también el arreglo de Goteras.
  - Puesto por API (`asc`): categoría Juegos › Puzle + Palabras; derechos «sin contenido de terceros»; copyright «2026 Marome
    Apps» (decisión de Josu); edad: todo NONE salvo violencia de dibujos INFREQUENT_OR_MILD (Escuadrón dispara, misterios de
    asesinatos); precio gratis (base ESP); disponibilidad en los 19 territorios del 01/12, sin territorios nuevos; lanzamiento
    MANUAL; locales es-ES y **en-US nuevo**: descripción, palabras clave, subtítulo, texto promocional, URLs; datos de revisión
    (contacto copiado del de TestFlight, sin cuenta demo, notas en inglés explicando gratis/IAP). `asc validate`: 0 errores.
  - URLs: `https://kuizzy-web.pages.dev/{support,privacy}` y `/en/...`. Las páginas están en `~/Developer/app-sites/kuizzy`
    (ES/EN, «no recogemos datos»). **Publicadas el 2026-12-02** en el proyecto Pages `kuizzy-web` (creado con `--force`: sin él,
    wrangler 4.161 delega en Workers y falla); las 7 rutas dan 200. Volver a publicar: `wrangler pages deploy kuizzy
    --project-name kuizzy-web --branch main` desde `app-sites` (sin `--force`).
  - Capturas (solo es-ES; en-US usa las del idioma principal): iPhone 6,9" (7), iPad 13" (7), Watch Ultra (5), sacadas en
    simuladores temporales (borrados) con `NR_PASS=1`, las reglas marcadas como vistas (`nr.seenRules.<juego>`) y los ganchos
    `NR_GAME`/`NR_DEMO`/`QW_GAME`/`QW_DEMO`. JPEG: ASC rechaza PNG con canal alfa. Ojo: con `NR_DEMO`/`QW_DEMO` Escuadrón muere
    en ~15 s; capturar a los ~10 s.
  - **Error mío corregido antes de subir:** la descripción ES nombraba «10 en 60», «Cifras» y «Escalera de palabras», que no
    están en el catálogo (12 juegos; en inglés no está Trocitos).
  - **Falta, a mano en App Store Connect:** (1) Privacidad de la app → «No recogemos datos» y publicar (la API no puede);
    (2) ~~añadir la IAP en la página de la versión~~: Josu no ve esa sección (2026-12-02). Con el modelo de IAP por versiones, la IAP va como un elemento más del envío: `asc review submissions-create`, añadir la versión 1.0, `asc iap versions submit --version-id fc536d30-8cd1-4f40-b866-1d3f5a231666 --submission <id> --confirm` (IAP v1, READY_FOR_REVIEW) y `asc review submissions-submit`; (3) comprobar
    el acuerdo de apps de pago; (4) enviar a revisión.
- 2026-12-02 — **Versión 1.0 + IAP «Kuizzy completo» ENVIADAS a revisión** (07:41 UTC, envío `5bca3f2f-1609-4cf3-a3f7-d5a72d372a16`,
  `WAITING_FOR_REVIEW`; versión 1.0 con build 80 e IAP v1 en `WAITING_FOR_REVIEW`). Lanzamiento MANUAL: aprobada no sale sola.
  - Tropiezos, para no repetirlos: (1) Apple rechazó la versión hasta que Josu pulsó **Publicar** en Privacidad de la app (guardar
    no basta: «You must have published answers to your app's data usages»). (2) La IAP no aparece en la página de la versión: va
    como elemento del envío. Ya estaba en un borrador previo (`5bca…`, no creado por mí; tipo de elemento 17 = inAppPurchaseVersions,
    se ve decodificando en base64 el id del elemento) y por eso `asc iap versions submit` daba «only Prepare for Submission»;
    la solución fue meter la versión de la app en ESE borrador y enviarlo. Quedó un borrador vacío mío (`8c54ae4a…`), sin uso.
- 2026-12-02 — **Game Center (versión 1.1).** Pedido de Josu. Fusionado en `main` el mismo día, a petición suya (Xcode Cloud no
  ve ramas nuevas, solo `main`). La 1.0 en revisión es la build 80, de la etiqueta **`v1.0`** (`52d859a`): un arreglo para la
  1.0 tendría que salir de ahí, no de `main`.
  - 27 clasificaciones (ids en `Quizzy/Support/GameCenterBoards.swift`, iguales en ASC): **diarias** (recurrentes, cada día a las
    **06:00 UTC** = 07:00 Madrid / 00:00 México / 01:00 Nueva York; no hay corte que valga para España, América y EE. UU. a la vez,
    este solo mezcla días en partidas de madrugada) con el tiempo del diario de iPhone/iPad (`ELAPSED_TIME_SECOND`, menor es mejor),
    por idioma salvo Laberinto, y Flechazo con niveles superados; **de siempre** con el récord de cada arcade del reloj y de
    Escuadrón del iPhone. Fuera: los dos misterios (se repiten el mismo día) y los diarios del reloj (otros tableros).
  - Código: `GameCenter.swift` (sesión callada al arrancar, sin pantalla; la de inicio de sesión solo sale desde Ajustes →
    «Clasificaciones»; envío solo con sesión; en DEBUG escribe `GCSUBMIT <id> <puntos>`). Enganches: `PuzzleProgress.recordTime`
    (solo si la partida es `todaysPuzzleID` de su tipo; el minicrucigrama guarda su tiempo como `.crossword`), fin de partida de
    `WatchArcadeStage`, Brinco, Escuadrón del iPhone y Flechazo. Permiso `com.apple.developer.game-center` en `project.yml` (ficheros
    `.entitlements` generados). `MARKETING_VERSION` 1.1 en la rama.
  - ASC por API: detalle de Game Center creado, 27 clasificaciones con nombre ES/EN (máx. 30 caracteres: «Mini Crossword (Spanish)»
    no cabía → «Spanish Mini Crossword · today»), capacidad GAME_CENTER añadida a `com.maromeapps.quizzies` y a `.watchkitapp`.
    **Al enviar la 1.1:** las clasificaciones van en el mismo envío que la versión (`asc review items-add` con
    `gameCenterLeaderboardVersions`, o el flujo de la skill asc-release-flow) y la versión debe tener Game Center activado
    (`asc game-center app-versions create`).
  - Verificado: builds iOS y reloj; todos los tests (`GamesLanguage` comprueba ids, solo diario de hoy, minicrucigrama); en
    simulador, Anygram diario terminado con `NR_AUTOWIN` → `GCSUBMIT kuizzy.daily.anygram.es 5`, y Escuadrón del reloj con piloto
    → `GCSUBMIT kuizzy.arcade.planes 720` (sesión imposible en simulador: GKError 3, sin efecto en el juego). **Sin verificar:** nada
    con cuenta real (que las puntuaciones lleguen y se vean, el corte diario, la pantalla de inicio de sesión desde Ajustes, el
    reloj enviando con la sesión del iPhone) ni la fila de Ajustes en captura (simulador sin toque).
- 2026-12-02 — **Palabro (reloj): teclado propio con las letras coloreadas.** Josu: «es muy difícil jugar porque en el teclado no te
  marca qué letras ya se han usado». El teclado era el del sistema (campo de texto), que no se puede colorear; solo había una línea
  «Fuera: …» que desaparecía al abrirlo. Ahora: teclado alfabético en la propia pantalla, 7 por fila (ES con Ñ; EN sin ella), cada
  letra con lo mejor que se sabe (verde > ámbar > gris apagado = no está), borrar y «Probar» (verde con 5 letras). Encima, una tira
  con lo que se va escribiendo (con el teclado a la vista la rejilla queda arriba; se sube con la Corona) y la fila actual de la
  rejilla también lo muestra. Al abrir y tras cada intento la vista se coloca en la tira. La entrada del sistema queda debajo
  como alternativa («Dictar o escribir»). Una palabra que no vale ya no borra lo escrito.
  - Gancho DEBUG nuevo: `QW_WORDLE_GUESSES=CASAS,PERRO` (intentos hechos) y `QW_WORDLE_TYPED=TR` (lo escrito), con `QW_GAME=wordle`.
  - Verificado en Watch Series 12 de 42 y 46 mm temporales (borrados): capturas con 3 intentos y 2 letras; tras dos ajustes (en
    42 mm «Probar» quedaba cortado; luego la tira quedaba bajo la barra) cabe todo sin desplazar. Builds del reloj e iOS.
    **Sin verificar:** pulsar teclas (simulador sin toque), si las teclas de ~26 pt se aciertan bien con el dedo en el reloj
    real, la versión inglesa en captura y VoiceOver.

- 2026-12-03 — **Ficha de la App Store mejorada (para la 1.1) y correos de prensa.** Pedido de Josu. La 1.0 ya está publicada
  (`READY_FOR_DISTRIBUTION`, en la tienda desde el 2026-12-02).
  - Diagnóstico: capturas crudas sin titular (la 1.ª, la portada con «0 de 12»; sin Palabro; Decoder y autodefinido vacíos),
    nombre «Kuizzy» a secas, sin ficha es-MX (la que se indexa en Latinoamérica y EE. UU.), en-US con capturas en español y la
    tienda listando solo «Español» como idioma.
  - **Textos (por API, fuente en `metadata/`, se suben con `asc metadata push --app 6835185679 --version 1.1 --dir metadata`):**
    nombre «Kuizzy: pasatiempos diarios» / «Kuizzy: juegos de palabras» (es-MX, ficha nueva) / «Kuizzy: Daily Puzzle Games»;
    subtítulos, palabras clave sin repetir lo del nombre, descripción con secciones, «Novedades» de la 1.1 (faltaba y es
    obligatoria). No se usa «Wordle» en ningún campo (marca del NYT). En la 1.0 publicada solo se cambió el texto promocional
    (lo único editable). `asc` no tiene credenciales guardadas: exportar `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_PRIVATE_KEY_PATH`.
  - **Capturas nuevas con titular, subidas a la 1.1:** 9 por juego (misterio, portada, Palabro, Anygram, Decoder, Flechazo,
    autodefinido, Escuadrón, panel del reloj), iPhone 6,9" e iPad 13", en es-ES y **en-US (antes no tenía)**. es-MX no lleva:
    usa las del idioma principal. Las del reloj no se tocaron. Se hacen con `Tools/ficha/`: `capturas-iphone.sh` (iPhone 18 Pro,
    1206×2622) y `capturas-ipad.sh` (iPad Pro 13" temporal, lo crea y lo borra) sacan las pantallas con los ganchos, y
    `compose.py` (Pillow, en un venv) las compone a 1320×2868 / 2064×2752 con titular. Gancho nuevo
    `NR_WORDLE_GUESSES=CARTA,TINTE` (con `NR_WORDLE_FIXTURE=1`): intentos reales en vez del inventado «TZZCZ».
  - **Idiomas en la tienda:** `Quizzy/es.lproj` y `en.lproj` con un `InfoPlist.strings` vacío; la App Store lista los idiomas
    por las carpetas `.lproj` del bundle. Efecto secundario esperado: en un iPhone en inglés, las piezas del sistema pasan a
    inglés (antes salían en español).
  - **Web** (`~/Developer/app-sites/kuizzy`): portada con botón de la App Store, banner de app y capturas; página de prensa
    (`/prensa`, `/en/press`) con datos, capturas, icono y ZIP. **SIN PUBLICAR**: el despliegue con wrangler lo bloqueó el
    clasificador de permisos; lo tiene que lanzar Josu (`wrangler pages deploy kuizzy --project-name kuizzy-web --branch main`
    desde `app-sites`). Los correos enlazan `/prensa`: no enviar antes de publicar.
  - **Prensa:** `docs/PRENSA.md` con 10 medios verificados (buzón y pieza reciente de cada uno), un correo por medio y uno
    genérico. Microsiervos pide que no se le escriba con IA: solo hay notas. Los borradores NO se crearon en Mail (no estaba abierto y MailCTL no lo abre): los textos están en el fichero.
  - Verificado: build iOS con el reloj, los 8 tests, las 36 capturas revisadas en hoja de contacto, `en.lproj`/`es.lproj` dentro
    del `.app`, subida a ASC (9/9 en cada juego). **Sin verificar:** cómo se ve la ficha en la tienda (no se ve hasta publicar
    la 1.1), que en-US herede las capturas del reloj y es-MX todas, que el nombre nuevo esté libre (Apple lo comprueba al
    enviar), que la tienda pase a listar inglés, la web en un navegador, y que los buzones de los medios estén atendidos.
  - Pendiente / ideas no hechas: ~~pedir valoración dentro de la app~~ (hecho el mismo día, entrada siguiente), vídeo de vista previa, fichas en-GB/ca (se indexan en España), eventos en la app.
- 2026-12-03 — **Petición de valoración (iPhone) y nombre personal fuera de los correos.** Pedido de Josu.
  - `Quizzy/Support/ReviewPrompt.swift`: `ReviewRule` (reglas puras) + `ReviewPrompt` (cuenta y `AppStore.requestReview(in:)`).
    Se pide al CERRARSE la hoja de resultado de una partida ganada (`PZResultSheet.onDisappear`), si no hay navegación
    pendiente a otro juego (`PZPendingNav.hasPending`), con 5 victorias en 2 días distintos, una vez por versión y 120 días
    entre peticiones. Las victorias se guardan como `juego|aaaa-mm-dd` sin repetir (reabrir un resultado no cuenta).
    En DEBUG no pide nada salvo con `NR_REVIEW=1` (en el simulador sale siempre y ensuciaría las capturas). Solo iPhone/iPad;
    el reloj no pide. Test: `python3 Tests/ReviewPrompt/run.py` (10 comprobaciones).
  - **Sin verificar:** el aviso en pantalla. En TestFlight el sistema no lo enseña nunca; solo se verá en la versión de la
    tienda. Tampoco se probó en simulador con `NR_REVIEW=1` (hace falta ganar una partida a mano y no hay teclado).
  - `docs/PRENSA.md`: los correos ya no dicen «Soy Josu» ni firman «Josu Martínez»; firman «Marome Apps». Ojo: el remitente
    del correo seguirá mostrando el nombre de la cuenta desde la que se envíe.
  - **El nombre en la tienda NO se puede cambiar desde aquí.** La ficha muestra «Josu Martinez Gonzalez» como
    desarrollador/vendedor porque la cuenta del Apple Developer Program es INDIVIDUAL: Apple pone el nombre legal y no hay
    campo ni API para cambiarlo. Solo se cambia pasando la cuenta a ORGANIZACIÓN (hace falta entidad jurídica con número
    D-U-N-S; un autónomo sin sociedad no vale) pidiéndolo a Apple Developer Support. El copyright ya dice «2026 Marome Apps».
- 2026-12-04 — **Versión 1.1 ENVIADA a revisión** (12:42 UTC, envío `8c54ae4a-13f9-4ff3-bdb7-1d76d446c0bc`, `WAITING_FOR_REVIEW`).
  Pedido de Josu. Va con el **build 94** (`af9e1aa`), las 27 clasificaciones de Game Center y la versión 2 de la compra.
  Publicación **automática al aprobarse** (`AFTER_APPROVAL`; la 1.0 fue manual).
  - **Tropiezo, para no repetirlo:** los builds de «Internal TestFlight Build» son `INTERNAL_ONLY` y NO se pueden adjuntar a
    una versión de la tienda («The specified pre-release build could not be added»). Para enviar a revisión hay que lanzar
    «External TestFlight Build» (da `APP_STORE_ELIGIBLE`); no llega a los testers públicos si no se añade al grupo.
  - Notas de revisión reescritas: explican Game Center (sesión callada, Ajustes → Clasificaciones) y ya no dicen «sin red».
  - **Compra promocionada** (`ef28aa22-682e-4cc1-99c1-b4a02968b4ee`, visible para todos): la imagen no se puede subir a una
    versión de IAP aprobada, así que se creó la **versión 2** de la compra (`081faf8a-f97f-4074-ae84-40eb4e836d7b`, mismos
    textos) con la imagen y va en el mismo envío. Imagen: `metadata/iap/kuizzy-completo-promo.png`, generada con
    `Tools/ficha/promo_iap.py` (nueve fichas y un candado abierto; sin texto y distinta del icono, como pide Apple).
  - **Nominación para destacados** en BORRADOR, sin enviar (`9a24e711-59e0-4c9e-97e7-dd5b13701bf2`, tipo APP_ENHANCEMENTS,
    fecha 2026-12-10, texto en inglés de 974 caracteres; el límite es 1000). La envía Josu si le parece bien el texto.
  - **Sin verificar:** nada de Game Center con cuenta real (ver 2026-12-02), el aviso de valoración en pantalla, y que Apple
    acepte la imagen promocional. El nombre de la compra en inglés es «Kuizzy Complete» pero las notas de revisión dicen
    «Kuizzy Full» (venía así de la 1.0).
- 2026-12-05 — **Versión 1.1 APROBADA y en la tienda** (los 29 elementos del envío `APPROVED`: versión, 27 clasificaciones, IAP v2
  con la imagen; compra promocionada `APPROVED`). Build 94 = etiqueta **`v1.1`** (`af9e1aa`). Comprobado con la API pública
  de la tienda (es, us, mx): nombres nuevos aceptados («Kuizzy: pasatiempos diarios» / «Daily Puzzle Games» / «juegos de
  palabras»), idiomas EN y ES, 9 capturas de iPhone y 9 de iPad en las tres fichas (es-MX hereda las de es-ES).
  **Sin verificar:** la ficha vista en un dispositivo, las capturas del reloj en en-US/es-MX, Game Center con cuenta real
  y el aviso de valoración. Nominación para destacados: sigue en borrador.
- 2026-12-05 (2) — **Web publicada y nominación enviada** (pedido de Josu). `wrangler pages deploy kuizzy --project-name
  kuizzy-web --branch main` desde `~/Developer/app-sites` (despliegue `a850fecb`); comprobado por HTTP: portada con enlace a
  la App Store, `/prensa`, `/en/press`, capturas y los dos ZIP. Sin ver en navegador. Nominación `9a24e711…` `SUBMITTED`
  (11:07 UTC, fecha de publicación 2026-12-10). Ya no falta nada para enviar los correos de `docs/PRENSA.md`.
- 2026-12-05 (3) — **Capturas con el marco real de los dispositivos (versión 1.1.1).** Pedido de Josu: usar `frames` en vez del
  marco genérico. iPhone 18 Pro plata, iPad Pro 13" (2024) y Watch Ultra 3 con correa Alpine negra (panel del reloj: 2 × 2).
  - `Tools/ficha/enmarcar.sh <dir_trabajo> <python_con_pillow>`: enmarca las capturas en bruto con `frames` y llama a
    `compose.py`, que ahora pega los `*_framed.png` con su sombra (sin ellos sigue dibujando el marco genérico). `find()` busca
    primero el nombre exacto: con los `_framed`, «hub» cogía «hub2». Ojo: `frames frame -o` sobrescribe ficheros homónimos.
  - Las capturas de una versión publicada NO se pueden cambiar: hace falta versión nueva. Creada la **1.1.1**
    (`edc55de9-cd99-4e22-a0b7-a428bedc3fb3`, publicación automática), `MARKETING_VERSION` 1.1.1, sin cambios de código.
    Localizaciones: es-ES `c51ad8e5-…`, en-US `6455941d-…`, es-MX `6f87017e-…`. 36 capturas subidas (9/9 iPhone e iPad en
    es-ES y en-US; las 5 del reloj se copiaron solas en es-ES). «Novedades»: «Pequeños ajustes…».
  - Revisadas en hoja de contactos antes de subir. **Sin verificar:** en la tienda. La web y los ZIP de prensa siguen con las
    capturas del marco genérico (actualizar cuando la 1.1.1 esté publicada).
- 2026-12-05 (4) — **Versión 1.1.1 ENVIADA a revisión** (19:52 UTC, envío `62588f55-529a-4886-b614-f5a18ae8a0fc`, build 99 de
  `0546684`, publicación automática). Solo lleva las capturas con marco real; el código es el de la 1.1.
- 2026-12-06 — Sudoku (juego 13), Marcianitos en iPhone, semillas del reloj separadas, lupa en Trocitos:
  - **Sudoku** (`SudokuModel.swift`, compartido con el reloj; `SudokuGame.swift`; `WatchSudokuView.swift`).
    Generador propio: rejilla base barajada + vaciado que conserva solución única; nivel por técnicas lógicas
    (1 = simples; 2 = casillas bloqueadas/parejas desnudas; 3 = parejas ocultas, tríos, X-wing). Diario: nivel
    al azar por semilla (fácil/medio/difícil). Kuizzy completo elige «Otro sudoku»: Fácil 9×9, Medio 9×9,
    Rápido 6×6. **Difícil solo sale como diario** (decisión mía, no pedida). Reloj: 4×4 del 1 al 4.
    Sin idioma (ids sin `en-`). Pista: rellena la casilla elegida (o la siguiente deducible) y suma +2 min.
    Test: `Tests/Sudoku/run.py` (46 comprobaciones; difícil siempre nivel ≥2, ~9 ms de media).
    Ganchos DEBUG: `NR_GAME=sudoku`, `NR_SUDOKU_LEVEL=easy|medium|hard|quick`, `NR_SUDOKU_FILL=n`;
    reloj `QW_GAME=sudoku`, `QW_SUDOKU_FILL=n`.
  - **Sin tabla de Game Center para Sudoku**: hay que crearla en ASC y sale con una versión. Pendiente.
  - **Marcianitos en iPhone** (`AliensGame.swift`): mismo motor `AlienWorld` del reloj, con opciones que en el
    reloj quedan apagadas (`big`, `entries`, `extras`, `speedScale`, márgenes, `drawsHUD`): formaciones 10×5
    (10 dibujos), entrada en vuelo por curvas, tiradores con disparo apuntado (oleada ≥2), picados en
    escuadrilla (≥3), nodriza con barra de vida cada 5 oleadas. `WatchAliensView` va en `#if os(watchOS)` y el
    fichero se comparte con iOS en `project.yml`. Récord `arcade.aliens.best`. Medido en simulador: 60 dibujados/s.
    Test `Tests/Aliens/run.py` (13: reloj sigue 6×4 sin extras; iPhone entra, forma, tiradores, nodrizas caen).
    Ganchos: `NR_GAME=aliens`, `NR_DEMO=1`, `QW_WAVE=n`, `QW_GOD=1`, `QW_FPS=1`.
  - **Arcade en iPhone**: dos tarjetas; sin pagar, un arcade gratis al día que rota con
    `FreeTier.freeArcadeIndex` (el bloqueado abre el paywall).
  - **Semillas del reloj separadas** (`PuzzleSeed.Device`): el reloj usa un splitmix64 de la semilla del iPhone;
    Palabro del reloj = palabra desplazada media lista, ids `w-d-day-N` (`en-` va SIEMPRE antes de `w-`, porque
    `PuzzleLanguage.from(puzzleID:)` mira el prefijo `en-`). Instantánea de Anygram del reloj y prefetch solo se
    reutilizan si el id acaba en `-<semilla>`. Efecto único al actualizar: los diarios del reloj de ese día cambian
    y las partidas a medias del reloj se reinician.
  - Trocitos: el contador de pistas usa `magnifyingglass` en vez de `paintpalette.fill`.
  - **No verificado**: tacto real (arrastre de la nave, toques del sudoku), iPhone/reloj físicos, y si la
    dificultad de Marcianitos y de cada nivel de sudoku se siente bien a una persona.
- 2026-12-07 — Laberinto: modo «Bola» (laberinto de inclinar con agujeros):
  - Selector Bola/Camino arriba en Laberinto (`@AppStorage("maze.mode")`, por defecto Bola). Los dos completan el
    mismo diario (`puzzle.id`). La bola usa tablero propio 7×10 (`TiltMazeLevel.make(mazeID:)`, misma semilla,
    otra sal): el de 12×16 deja casillas pequeñas para una bola. Motor sin UI en `TiltMazeModel.swift`, vista en
    `TiltMazeBoard.swift`.
  - Agujeros: en tramos rectos de la ruta, pegados a un lado (carril seguro de 0,25 casilla); en curvas, en la
    esquina exterior (se cae quien se pasa); hasta 4 en callejones. Nunca en entrada, meta, banderas ni dos
    seguidos. Dos banderas (1/3 y 2/3 de la ruta): al caer vuelves a la última. Meta = agujero dorado.
  - Control: gravedad de Core Motion relativa a la postura al empezar («Recalibrar», icono `level`) y arrastrar
    sobre el tablero (manda sobre el sensor; es lo único en el simulador). Mapeo por orientación de la interfaz.
  - Pista: ruta punteada 5 s, +2 min. Referencia de tiempo con el tablero 7×10 (90 s); la media PERSONAL de
    Laberinto mezcla los dos modos (no separado a propósito: es el mismo juego en estadísticas).
  - Test `Tests/TiltMaze/run.py`: 300 tableros resueltos por el piloto sin caer, nunca atraviesa paredes ni sale.
    Descartado al depurarlo: «tableros imposibles» — las 7.033 caídas iniciales eran del piloto (apuntaba a la
    casilla siguiente sin pasar por el punto seguro de la actual), no del generador.
  - Ganchos DEBUG: `NR_GAME=maze`, `NR_MAZE_MODE=ball|path`, `NR_DEMO=1` (piloto automático).
  - **No verificado**: el acelerómetro de verdad (simulador sin sensor), el mapeo en apaisado, si la sensibilidad
    (24 casillas/s² por g, tope 0,5 g) y el carril junto a los agujeros se sienten bien en la mano. Reloj sin cambios.
- 2026-12-07 — Versión **1.2** (`MARKETING_VERSION` en `project.yml`; iPhone y reloj a la vez, comprobado en los
  Info.plist del build). Incluye Sudoku, Marcianitos en iPhone, semillas del reloj separadas y Laberinto de bola.
- 2026-12-07 — `asc` ya no tiene credenciales en el llavero (`asc auth status` → `credentials: []`). Se lanza igual
  pasando la clave del proyecto por entorno, solo para ese comando:
  `ASC_KEY_ID=AW7HJ2N6AV ASC_ISSUER_ID="$(cat ~/.appstoreconnect/issuer_id)" ASC_PRIVATE_KEY_PATH=~/.appstoreconnect/private_keys/AuthKey_AW7HJ2N6AV.p8 asc xcode-cloud run ...`
  Así salió el build 103 (1.2) de «Internal TestFlight Build».
- 2026-12-09 — **Pantalla exterior del iPhone Duo.** Josu: «la app debería sentirse natural también en la pantalla exterior del
  Duo, y no lo hace».
  - Medidas (perfil del simulador `iPhone Duo`, `capabilities.plist`): exterior **1398×2034 px @3x = 466×678 pt**; interior
    669×951 pt. En la exterior la barra del sistema va en VERTICAL a la derecha (atrás, «?», menús) y al contenido le quedan
    ~370×580 pt (un iPhone 18 Pro da ~402×730). El problema no es el ancho: es que es ~150 pt más BAJA.
  - **Cómo verla en simulador:** crear un `iPhone Duo` temporal y arrancarlo; arranca CERRADO (exterior activa). Capturar con
    `simctl io <udid> screenshot --display=1` (la interior es `--display=3`). Encender/apagar pantallas en caliente con
    `simctl io … screenConfig --display=N power on|off` colgó SpringBoard: reiniciar el simulador lo arregla. No hay forma de
    abrirlo (pose «book»/abierto) sin RocketSim, que no está instalado.
  - Arreglos (todos limitan por ALTO además de por ancho; en un iPhone normal el límite no muerde):
    - **Anygram:** fallo real. En español el tablero ignoraba `maxHeight` (solo el inglés lo respetaba) y en pantallas bajas se
      montaba encima de la rueda. Ahora el tablero se queda con el alto que sobra (`layoutPriority`) y encoge las casillas;
      con < 640 pt la rueda baja de 176 a 160.
    - **Trocitos:** en vertical el tablero recibe `maxHeight = alto − portraitReserve (300)`; las fichas encogen (mín. 46 pt)
      y Mezclar/Borrar/Enviar se ven sin desplazar.
    - **Sabueso:** `portraitBoardSide`: lado = mín(ancho, alto − `controlsReserve` − título, con suelo de 240). «Comprobar el
      caso» queda a la vista.
    - **Mini autodefinido** (≤ 7 filas): sin `ScrollView`, cabe entero. El autodefinido grande sigue desplazándose (como antes).
    - **Bombilla de pista** (`PZHintToolbarItem`, en Sudoku, Trocitos, Laberinto, Autodefinido y Sopa): en iOS 27.1+
      `.axisBehavior(.verticalPreferred)` y sin el círculo de color cuando `toolbarVerticalEdge` no es nil. Antes, por ser vista
      personalizada, SwiftUI la dejaba sola en una barra horizontal arriba mientras atrás y «?» iban en la vertical.
  - **Decoder:** el aparato tiene mínimos fijos (filas de 44 pt, mando ≥ 88 pt, tapa ≥ 92 pt) y en la exterior no cabía.
    Decidido por Josu el mismo día: **sin tapa en pantallas bajas** (`lidless`, alto < `lidlessBelowHeight` = 640, leído con
    `onGeometryChange`). La tapa NO era solo decoración: sus dos lámparas eran el ÚNICO cambio de modo Diario/Infinito. Sin
    tapa, el menú «…» de la barra gana una sección «Modo» que llama al mismo `selectMode` (candado y venta incluidos).
    Verificado en captura: en la exterior cabe entero sin desplazar; en iPhone 18 Pro idéntico al de antes (con tapa).
    **Sin verificar:** abrir ese menú y cambiar de modo desde él (simulador sin toque).
  - Revisados y bien sin cambios en la exterior: portada, Palabro, Flechazo, Laberinto, Hashtag, Elemental (desplaza, es texto),
    Sopa (la lista de palabras desplaza), Sudoku y Escuadrón.
  - Verificado: build iOS (con el reloj); todos los tests (`Tests/Squadron` falló 1 de 4 ejecuciones, intermitente: también
    pasa en `main` y su motor no se tocó; no se investigó); capturas de la exterior antes/después; capturas en iPhone 18 Pro de
    `main` frente a la rama en Anygram, Sabueso, Trocitos, mini y Sudoku: idénticas salvo el reloj de la partida.
    **Sin verificar:** iPhone Duo real; pantalla INTERIOR y pose de libro (no se pueden poner en el simulador sin RocketSim);
    la transición abrir/cerrar en marcha; apaisado en la exterior; inglés (Anygram en inglés usa el mismo camino con tope
    190/220); y nada tocando (simulador headless).
- 2026-12-10 — **TestFlight público + reloj: Goteras vuelve al control original y Brinco dispara y tiene mejoras.** Pedido de Josu.
  - **TestFlight público:** «External TestFlight Build» lanzado con `main` en `54fe0bb` (Duo + Decoder sin tapa) → **build 110**.
    No lleva lo del reloj de esta entrada (salió antes) y se dejó SIN asignar. Tras el cambio del reloj, **build 112**
    (`52aa47f`, externo, VALID) añadido a «Internal» y «Público» con `--submit` (`--group` admite una lista separada por
    comas; repetido falla): interno `IN_BETA_TESTING` al momento, externo `WAITING_FOR_BETA_REVIEW`. Es el primer build
    externo de la versión 1.2, así que pasa revisión de Apple (los siguientes de la 1.2 entran sin esperar).
  - **Goteras:** vuelta al control ORIGINAL (anterior al 2026-11-29): la Corona continua fija la posición del fontanero de bidón
    a bidón; fuera los puestos y `crownSteps`. A cambio, **cubo más grande**: boca de 26 pt (antes 18, `LeakWorld.bucketHalf`)
    y recoge a ±16 pt (antes ±11 en el original, ±14 con los puestos; `catchReach`). Ritmo de gotas sin tocar.
    `Tests/Leaks` reescrito (16 comprobaciones: Corona continua, posición lineal, 24 min de piloto sin perder gotas).
    **Descartado por Josu, no volver:** puestos con Corona continua (se pasaba) y Corona por pasos (no le gustó).
  - **Brinco:** tocar la pantalla jugando dispara **tinta** hacia arriba (recarga 0,3 s; elimina el cangrejo que toca, +5).
    **Mejoras** en burbujas sobre algunos apoyos (desde 300 pt de altura; como mucho una cada 420 pt, 10 % de los apoyos
    firmes libres): **escudo** (salva UNA vez: de un cangrejo o de una caída, que te devuelve con un chorro largo),
    **submarino** (2,2 s subiendo a 600 pt/s, sin apoyarse ni chocar; los cangrejos que toca salen volando), **casco de buzo**
    (12 s: tocar un cangrejo lo elimina en vez de aturdir) y **tinta triple** (10 s, tres chorros en abanico; añadida por mí
    para el «…» de Josu). Iconos de las activas en una segunda fila bajo el marcador (en la primera pisaban la hora: visto
    en captura). `WatchJumpView` va ahora en `#if os(watchOS)` para poder compilar el motor en el test.
    Ganchos DEBUG: `QW_JUMP_POWER=shield|sub|helmet|ink3` (empieza con ella), `QW_JUMP_ITEMS=1` (muchas mejoras).
    Test nuevo `Tests/Jump/run.py` (15: recarga y tinta triple, escudo salva una caída y no dos, submarino, 12 partidas de
    piloto que disparan y cogen mejoras, casco: cangrejos chocados sin aturdir).
  - Verificado: tests (todos; `Tests/Squadron` volvió a fallar 1 de 5 por «montaña (iPhone): 4 choques» con tope 3:
    intermitente, depende del terreno al azar, NO tocado aquí — subir el tope o fijar semilla si molesta), builds iOS y reloj,
    capturas en Watch 42 mm temporal (borrado) de Goteras y Brinco (inicio, cada mejora puesta, burbujas, cangrejos) y
    ≥ 63 dibujados/s con tinta triple, cangrejos y mejoras. **Sin verificar:** tocar para disparar en el reloj real (que el
    toque no se confunda con el arrastre de 4 pt), el control de Goteras con la Corona real y el cubo nuevo, y el equilibrio
    (si las mejoras salen mucho o poco; se toca en `itemGap`/`itemChance`).
- 2026-12-10 (2) — **Escuadrón (iPhone y reloj, motor compartido): la dificultad sube más despacio.** Josu: «sube muy pronto de
  dificultad» (el mensaje llegó cortado tras eso). Antes `level = 1 + floor(time/20)` sin tope: nivel 4 al primer jefe (60 s),
  16 a los 5 min. Ahora `SkyWorld.level(at:)`: nivel 1 los primeros 75 s (`levelGrace` 30 + `levelEvery` 45), +1 cada 45 s,
  tope 12 (`maxLevel`). El nivel mueve ritmo de enemigos, su velocidad, la cadencia de bombarderos/cañones/lanchas/vagones y
  los picos de montaña; el arranque (nivel 1) es igual que antes.
  - Medido con el piloto automático (golpes por minuto, minutos 1→6, media de 8 partidas; el piloto es torpe, vale para
    comparar): reloj 10, 8, 15, 14, 16, 13 → 10, 8, 13, 10, 13, 11; iPhone 11, 12, 14, 15, 16, 10 → 10, 10, 9, 12, 11, 10.
  - `Tests/Squadron`: 3 comprobaciones nuevas de la curva (31). **Sin verificar:** jugado a mano; si el arranque en sí también
    le parece duro, eso es nivel 1 y no se ha tocado (`spawnT` inicial, `spawnScale` 0,7 en iPhone).
- 2026-12-12 — **Trocitos: sin desplazamiento cuando todo cabe, y la tira de palabras ya no se corta en seco.** Josu, con el
  Duo en la mano (pantalla exterior): «se muestra toda la pantalla, pero aun así te deja hacer scroll» y captura de la tira
  de palabras cortada a ras del borde.
  - **Causa MEDIDA** (gancho nuevo `NR_TROLAYOUT=1`, imprime `TROLAYOUT ventana=… contenido=…`): en la exterior del Duo la
    ventana útil es 382×562 pt y el contenido medía 630 (68 de más): desplazamiento REAL, no solo rebote. La reserva fija
    `portraitReserve = 300` era a ojo y debajo de los botones había 58 pt de margen vacío. En el iPhone 18 Pro pasaba lo
    mismo (738 en 724). Hipótesis descartada: «cabe y es solo el rebote del `ScrollView`».
  - Arreglo (`QuartilesGame.swift`, rama vertical): el tablero recibe el alto que sobra de verdad, con lo de encima y la
    fila de botones MEDIDOS (`onGeometryChange` → `portraitAboveHeight`/`portraitActionsHeight`); fuera `portraitReserve`.
    Margen inferior 40 → 8 en compacto (en ancho sigue 40: debajo va la lista de encontradas). Con las fichas en su mínimo
    aún faltaban 36 pt, así que en pantallas bajas (`tightBelowHeight` = 640, el umbral de Anygram y Decoder) el marcador
    pierde aire (14 → 6), el campo de entrada baja de 56 a 40 y los márgenes del tablero de 14 a 10. Ficha mínima 46 → 44
    (`minTileHeight`; no se llega). `.scrollBounceBehavior(.basedOnSize)` en vertical y en el panel apaisado: el
    `ScrollView` se queda solo como red por si algo no cabe (ventana muy baja; lista de encontradas en iPad).
  - Tira de palabras (`compactFoundList`): máscara con degradado de 28 pt SOLO en el lado donde quedan palabras ocultas
    (`onScrollGeometryChange` → `stripHidden`).
  - Medido después: Duo exterior 562 de 562 (fichas de 46,8 pt), iPhone 18 Pro 706 de 724 con el tablero igual que antes.
    Verificado: build iOS, todos los tests (`Tests/Aliens` falló 1 de 4, intermitente como `Squadron`, motor sin tocar),
    capturas en un `iPhone Duo` temporal (borrado) con 0, 8 y 41 palabras y en iPhone 18 Pro.
    **Sin verificar:** arrastrar de verdad (simulador sin toque: «no se desplaza» sale de que contenido ≤ ventana, no de
    probarlo con el dedo), el fundido del lado izquierdo al desplazar la tira, el Duo real, la pantalla interior, iPad e inglés.
  - Pendiente, visto de paso y NO tocado: las palabras nuevas se añaden al final de la tira y quedan fuera de la vista.
- **iPhone Duo: fuentes y reglas** (buscado el 2026-12-12 a petición de Josu; lo que sigue son notas, no trabajo hecho):
  - Apple: developer.apple.com/iphone-duo · «Preparing your app for iPhone Duo» (documentation/technologyoverviews/…) ·
    HIG «Designing for iPhone Duo» · Tech Talks 111461–111466 · foro, hilo 847644 («A Summary of the iPhone Duo Group Lab»).
    Repos: `artemnovichkov/iPhone-Duo-by-Examples` (MIT; un fichero por API; el útil) y `BleepingSwift/prepare-app-for-iphone-duo`.
    La skill `swiftui-expert-skill` trae `references/iphone-duo.md` con lo mismo resumido.
  - Reglas que aplican aquí: decidir por clases de tamaño y espacio ofrecido, nunca por dispositivo ni orientación (exterior =
    ancho compacto; interior = ancho y alto regulares y **no respeta el bloqueo de orientación**: puede salir apaisada). La zona
    segura es asimétrica (con la barra vertical, ~84 pt detrás y 0 delante): no suponer márgenes iguales. Una pantalla visual
    que no se desplaza y ocupa todo es un patrón que el HIG da por bueno. Elementos de barra con título Y símbolo (los de
    solo texto no pasan a la barra vertical). Juegos: cambiar de proporción antes que franjas negras y jugables en toda pose.
    `ArrangementView` (.split) para dos zonas hermanas (tablero + panel) con el corte sobre el pliegue;
    `GeometryProxy.reservedRegions(kind: .division)` para lienzos propios; `onHingeChange` solo para efectos, no para maquetar.
    Todo eso es iOS 27.1 (`#available`). La exterior no tiene regiones reservadas.
  - Para probar poses, Apple remite a **Device Hub** de Xcode 27.1 (cerrado, abierto, a medio plegar); no se ha probado aquí
    (el Mac no tiene Simulator.app). La pantalla interior se auditó ese mismo día: entrada siguiente.
- 2026-12-12 (2) — **iPhone Duo: pantalla interior auditada y arreglada; laberinto de bola con el Duo abierto.** Josu: «¿pero has
  adaptado la app?» (no: solo Trocitos en la exterior) y, con el Duo en la mano, «el maze de la bola, con la pantalla abierta,
  no va en el sentido correcto».
  - **Cómo imitar la interior SIN interfaz gráfica (nuevo):** con la app en primer plano en un `iPhone Duo` simulado,
    `xcrun devicectl device appResize start -d <udid> --preferred-size 669x951` (se queda abierto; es la sesión) y capturar con
    `simctl io <udid> screenshot --display=5` (pantalla «Resizable», sale a 669×951 @3x). Apaisada:
    `devicectl device appResize set -d <udid> --preferred-size 951x669`. Vale cualquier tamaño de 375 a 1280 (402×785 ≈ un
    iPhone). Límites: da el TAMAÑO y las clases de tamaño de la interior, no el pliegue ni las regiones reservadas, ni barra de
    estado; cerrar la app cierra la sesión (una sesión por lanzamiento) y **tras ~4 sesiones el simulador se queda en negro**:
    reiniciarlo. No tocar `screenConfig … power` (lo repetí y volvió a dejar la exterior en negro hasta reiniciar). Device Hub
    SÍ está (`Xcode-beta.app/Contents/Applications/DeviceHub.app`) pero solo tiene interfaz gráfica; `devicectl` ve el Duo
    simulado y gira (`device orientation set`) pero no cambia la pose.
  - **Auditoría** (portada, 13 juegos, 2 arcades y venta; exterior, interior vertical 669×951 e interior apaisada 951×669):
    bien sin tocar → portada (2 columnas), Sopa, Laberinto, Palabro, Elemental, Sabueso, Flechazo, Sudoku, Marcianitos, venta.
    Rotos → Autodefinido y mini, Decoder, y las tiras cortadas en seco. Funcionan pero desaprovechan la interior vertical
    (tablero con tope pensado para iPhone, hueco debajo) → Trocitos, Anygram, Hashtag: NO tocados. Escuadrón apaisado sale con
    franjas a los lados (campo limitado a 320 lógicos, decisión del 2026-11-25): NO tocado, y es justo lo que el HIG pide evitar.
  - **Laberinto de bola al revés con el Duo abierto.** Causa (documentación de Apple, no medida: el simulador no tiene
    sensor): sin `CMMotionManager.deviceMotionBody`, Core Motion entrega los ejes del APARATO; la interior está en la otra cara
    y el mapeo a mano por `interfaceOrientation` no lo sabe. Arreglo (`TiltMazeBoard.swift`): una vista vacía bajo el tablero
    (`TiltBodyAnchor`) se pasa como `deviceMotionBody` (iOS 27.0+; `UIView` cumple `CMBodyIdentifiable`) y el sistema entrega
    la gravedad ya alineada con la vista, también al girar y al abrir/cerrar; con eso se usa siempre el mapeo de vertical y el
    mapeo por orientación queda solo para iOS 26. **Riesgo sin verificar:** en un iPhone normal con iOS 27 el APAISADO pasa a
    depender de que el sistema gire los ejes (antes los giraba el código): probarlo en el iPhone 18 Pro además de en el Duo.
    Si la escena no está a pantalla completa (Split View), Apple dice que llegan los ejes del aparato: ahí el apaisado fallaría.
  - **Autodefinido y mini** (`CrosswordGame.swift`): el teclado ya no es un `safeAreaInset` común; va dentro del contenedor.
    Cuando sobra ancho (misma condición de antes: ancho > 1,2 × alto sin teclado) la rejilla ocupa todo el alto y pista y
    teclado van en una columna al lado (antes el teclado a todo lo ancho dejaba la rejilla en menos de media pantalla, también
    en un iPhone apaisado). En vertical la rejilla se muestra ENTERA sin desplazar si las casillas quedan ≥ 28 pt
    (`minFitCell`); si no, se desplaza como antes. En pantallas bajas (< 640 pt) pista y teclado se aprietan (teclas 42 → 36):
    en la exterior del Duo el 9×9 cabe entero con casillas de ~33 pt (antes 36 pt y había que desplazar).
  - **Decoder**: el aparato se dimensionaba solo por ancho (tope 560) y en la interior el mando quedaba fuera. Ahora
    `DeviceMetrics.fittingWidth` elige el ancho mayor que cabe de alto (suelo 300; por debajo se desplaza). Cambia también el
    iPad apaisado (antes se desplazaba).
  - **Borde fundido** común: `pzEdgeFade()` en `PuzzleDesignSystem.swift` (el de Trocitos, sacado a modificador) en la tira de
    sospechosos de Sabueso, la de palabras de Anygram y la de Trocitos.
  - Visto y sin explicar: en Laberinto (modo bola) en la exterior sale un círculo negro encima de la hora, en la barra vertical
    del sistema (no es de la app). No investigado.
  - **Sin verificar:** NADA en un Duo real — el sentido de la bola (es el arreglo entero), el pliegue (ninguna pantalla usa
    `ArrangementView` ni `reservedRegions`; no sé si algún tablero queda partido por él), abrir/cerrar a media partida; tocar;
    inglés; iPad (Decoder y Autodefinido cambian ahí y solo está razonado).
- 2026-12-12 (3) — **Trocitos, Anygram y Hashtag aprovechan la pantalla interior del Duo (y el iPad).** Josu: «arregla Trocitos,
  Anygram y Hashtag» (los tres «funcionan pero desaprovechan» de la auditoría anterior). Los tres tenían un tope fijo de
  iPhone. Se decide por el tamaño de la ventana, no por dispositivo; en un iPhone en vertical y en la exterior no cambia nada.
  - **Trocitos:** con ancho regular la columna pasa de 460 a 600 pt (`wideBoardWidth`) y bajo los botones se guardan 104 pt
    (`foundListReserve`) para que el título y la primera fila de encontradas se vean sin desplazar. La letra de la ficha
    crece a partir de 81 pt de alto (también en el apaisado de iPad).
  - **Anygram:** ventana ≥ 600×800 (`roomy`): casillas hasta 60 pt (antes 44) sin el tope de 300 pt de ancho, tablero centrado
    en su hueco, rueda de 250 pt con letras y puntería a escala (`AnygramWheelLetter.scale`). **Apaisado** (ancho ≥ 700 y
    > 1,2 × alto; interior girada, iPad e iPhone apaisados): tablero a la izquierda con todo el alto, rueda y palabras a la
    derecha. Antes iba apilado: tablero diminuto en el centro, y en un iPhone apaisado ni cabía. En inglés el tope de alto
    del tablero sube a 320 en esos dos casos (no sé por qué el inglés tenía tope propio; lo he mantenido).
  - **Hashtag:** con ≥ 500 pt de ancho útil el tablero crece hasta lo que deja el alto, tope 520 (antes 330 fijo), y el marcador
    se alinea con sus bordes. **Apaisado bajo** (iPhone apaisado): tablero a un lado y marcador, frase y leyenda al otro;
    antes la fila de abajo quedaba fuera de pantalla sin poder tocarla (fallo viejo, visto al comprobar).
  - Verificado: build iOS; las 13 suites de tests; capturas en un `iPhone Duo` temporal (borrado) con `devicectl appResize`:
    exterior, 669×951, 951×669, 402×785 (≈ iPhone), 874×402 (≈ iPhone apaisado), 834×1150 y 1180×820 (≈ iPad).
    **Sin verificar:** nada en un Duo, iPad o iPhone reales ni tocando (la rueda grande, las fichas grandes); el pliegue de la
    interior (el tablero de los tres lo cruza; no se usa `ArrangementView`); inglés; la exterior e iPhone «idénticos» está
    mirado en captura y razonado en el código, no comparado píxel a píxel.

- 2026-12-12 (4) — **Exterior del Duo: el nombre del juego va en la columna de botones; Escuadrón apaisado sin franjas.** Josu,
  con captura de Sopa en la exterior: «arregla también Escuadrón en apaisado. Luego, con el Duo cerrado, maximiza el espacio.
  ¿Puedes mover el nombre del juego a ese espacio vacío [bajo los botones de la barra vertical] y usar lo que queda libre?».
  - **Título en la columna** (`pzGameTitle(_:onlyInColumn:)` en `PuzzleDesignSystem.swift`; sustituye a
    `.navigationTitle(…).navigationBarTitleDisplayMode(.inline)` en los 12 juegos con barra). Con la barra del sistema en
    vertical (`toolbarVerticalEdge != nil`, iOS 27.1; se puede leer también desde el contenido, no solo desde un elemento
    de barra) el título se quita de la fila de arriba con `.toolbar(removing: .title)` — **la fila se cierra sola: ~60 pt
    más de alto** — y se escribe girado 90° al pie de la columna como `ToolbarItem(placement: .bottomBar)` con
    `.sharedBackgroundVisibility(.hidden)` y `.axisBehavior(.verticalPreferred)`. `PZQuarterTurn` (un `Layout`) reserva el
    hueco del texto girado; largo máximo 230 pt (encoge hasta 0,75 y luego corta). El título de navegación se conserva
    (VoiceOver). En el resto de pantallas (iPhone, interior, iPad, iOS 26) no cambia nada.
    Probado y descartado, por si se repite: `.topBarTrailing` lo mete en la cápsula de cristal de «?» y la bombilla, o lo
    deja pegado bajo los botones (un `ToolbarSpacer(.flexible)` no lo baja); `.bottomBar` sin ocultar el fondo lo pinta
    como un botón; título vacío también cierra la fila pero pierde el título para VoiceOver. Pintarlo desde el contenido
    en esa columna también funciona (la app puede dibujar ahí), pero habría que adivinar cuántos botones hay.
  - **Qué hace cada juego con la fila ganada** (visto en captura, exterior): Trocitos, Laberinto, Anygram, Decoder, mini y
    Autodefinido crecen solos (ya repartían el alto); Sopa enseña las 10 palabras sin desplazar. **Palabro** reservaba
    326 pt fijos para cabecera y teclado y dejaba ~70 pt vacíos bajo «Comprobar»: en ventanas bajas (< 640, como
    Trocitos y Decoder) reserva lo que miden de verdad (`statusHeight`/`keyboardHeight`), fichas de ~42 → ~47 pt; en un
    iPhone sigue igual. **Sabueso**: el título del caso iba en el contenido; en la exterior va en la columna
    (`onlyInColumn` + `PZBarAxisReader`) y su fila se la queda el tablero (~300 → ~340 pt de lado).
    Sin tocar, el tablero ya va a todo el ancho y lo que sobra queda debajo: Sudoku (~90 pt), Flechazo, Hashtag (tope de
    330 con 350 de ancho útil) y Decoder. Elemental es texto.
  - El «círculo negro» de Laberinto en la exterior (entrada anterior) ya no sale: estaba en la fila del título.
  - **Escuadrón apaisado** (`SquadronGame.swift`): fuera el tope de 320 lógicos y las bandas; el campo llena siempre la
    ventana. Escala = máx(mín(ancho/200, alto/300), ancho/480): interior del Duo girada 426×300 lógicos, iPad apaisado
    ~432×300, iPhone tumbado 480×221 (antes 320×300 a escala 1,34 entre dos bandas enormes). Como el campo es más ancho,
    llegan más enemigos: `SkyWorld.phoneSpawnScale(width:)` = 0,7 / √(ancho/220), 0,7 en vertical (igual que antes) y
    0,50 a 426. Raíz y no proporción porque los que apuntan convergen en el mismo avión (criterio mío). Islas, cañones,
    picos y barcos NO llegan más seguidos: en apaisado quedan más ralos.
    `Tests/Squadron` (43): los cinco jefes caen en 426×300 y en 480×221; golpes del piloto en 6 min, 73–82 en apaisado
    frente a 59–63 en vertical (el piloto solo se mueve de lado; orientativo).
  - Verificado: build iOS con el reloj; las 13 suites; capturas en un `iPhone Duo` temporal (borrado): los 13 juegos en la
    exterior antes/después, Sopa y Sabueso en 402×785, 669×951 y 951×669 (título arriba, como siempre), Escuadrón en
    exterior, 669×951, 951×669, 874×402 y 1180×820. **Sin verificar:** nada en un Duo real (que el rótulo salga igual
    que en el simulador, que no estorbe al pulgar); un título de caso largo de Sabueso con cuatro botones encima; la
    exterior en APAISADO (no sé dónde va la barra ni el rótulo); abrir/cerrar a media partida; Palabro terminado en la
    exterior (sale la barra de definición y el tablero encoge un poco en ese momento); inglés; VoiceOver; Escuadrón
    apaisado jugado a mano (dificultad con el campo ancho y, en iPhone tumbado, con solo 221 de alto) y el pliegue, que
    en la interior girada cruza el campo.
- 2026-12-13 — **Sopa con letra más grande; Laberinto de bola más rápido y sin banderas; Goteras llega al iPhone con
  ilustraciones de Codex.** Pedidos de Josu: «Sopa de letras: la fuente es muy pequeña», «en Laberinto, el de la bola, que
  vaya más rápido la bola, y sin checkpoints» y «trae el oil panic al móvil; rehazlo con más gráficos o mejor pídeselos a
  ChatGPT o a Codex».
  - **Sopa** (`WordSearchGame.swift`): letra de la rejilla del 45 % al 58 % de la casilla, en negrita redondeada (mín. 13);
    palabras de la lista 14 → 16 pt. Las casillas están pegadas (1 pt): más grande y se tocarían.
  - **Laberinto de bola** (`TiltMazeModel.swift`): `accel` 24 → 36 y `maxSpeed` 7 → 10,5 (×1,5; rozamiento igual). Sin
    banderas: `checkpoints` vacío, al caer se vuelve a la ENTRADA. Los agujeros siguen evitando donde iban las banderas
    (`formerFlags`) para que los tableros no cambien. Textos de reglas y ayuda actualizados. `Tests/TiltMaze` (300
    tableros resueltos por el piloto también a la velocidad nueva; comprobación nueva «sin banderas»).
  - **Goteras en iPhone/iPad** (`Quizzy/Games/LeaksGame.swift`, tercera tarjeta de Arcade, `PhoneArcade.leaks`; récord
    `arcade.leaks.best`; sin tabla de Game Center, como Marcianitos de iPhone). Motor `LeakWorld` compartido con el reloj
    (`project.yml`), con opciones nuevas cuyos valores por defecto son los del reloj: `pipeY`, `floorInset`,
    `barrelInset`, `columns`, `speedScale`, `bucketRise`; el estado (gotas, charcos, chispas, cubo, vidas…) pasa a
    `private(set)` para que el iPhone lo pinte. Campo de 200 lógicos de ancho (hasta 420 en apaisado, como Escuadrón).
    El fontanero va hacia el dedo (700 lógicos/s como mucho); dedo al borde = bidón. La caída se acelera en proporción a
    su largo (`speedScale` = caída / 127, la del reloj) para que el tiempo de reacción sea el mismo. Fontanero de ~118
    lógicos (el que da a la boca del cubo 30 de ancho), con tope del 42 % del alto en campos bajos (iPhone tumbado: si no,
    el cubo tocaba la tubería). Se balancea al andar y sale empapado 0,9 s tras un fallo. El reloj no cambia.
  - **Ilustraciones** (`Assets.xcassets/Leaks/leaks-*`, 812 KB): fondo de sótano, fontanero, fontanero empapado, barril,
    gota, charco y junta, generadas por Codex (`codex exec` con su herramienta de imágenes; encargo en
    `Tools/leaks-art/BRIEF.md`: personaje propio, nada de Game & Watch ni Mario). Ojo, para repetirlo: Codex guarda lo que
    genera en `~/.codex/generated_images/<sesión>/` y luego lo copia; las entregó sobre magenta aunque el PNG «tenga
    alfa». Se quitó el fondo con `Tools/leaks-art/key.swift` (`swiftc -O key.swift -o key`; `key <in> <out> <lado máx>`:
    quita el magenta con borde suave, limpia el tinte, recorta y reduce). Medidas usadas en `LeaksArt`: boca del cubo al
    4,5 % del alto y 71 % del ancho del fontanero; suelo del fondo al 83,6 % (se pidió 86 %).
  - Verificado: build iOS con el reloj; las 13 suites (`Leaks` 16/16: el reloj sigue igual); capturas en un `iPhone Duo`
    temporal (borrado) de la Sopa (exterior antes/después, 402×785, 669×951) y de Goteras con piloto (exterior, 402×785,
    951×669, 874×402); Goteras a 61 dibujados/s. **Sin verificar:** nada jugado con el dedo (arrastre, si 700/s es buena
    velocidad, si la dificultad con el dedo es la buena: con el dedo es más fácil que con la Corona); la tarjeta de
    Goteras en la portada (bajo el pliegue, sin captura); el laberinto de bola más rápido con el sensor real (puede
    resultar demasiado vivo: se toca en `TiltBall.accel`/`maxSpeed`); iPad real; inglés.
- 2026-12-13 (2) — **Game Center: tabla de Goteras del iPhone.** Pedido de Josu. Creada por API: `kuizzy.arcade.leaks.phone`
  (ASC `e7a345ff-3d4b-4555-9c7e-1cf334239bd5`; entero, mayor es mejor, mejor puntuación; «Goteras (iPhone) · récord» /
  «Leaks (iPhone) · best»), aparte de la del reloj (`kuizzy.arcade.leaks`, «Goteras · récord»), como Escuadrón.
  `GameCenterBoards.phoneLeaks`; `LeaksGame` la envía al perder. `Tests/GamesLanguage` cuenta 28. Gancho DEBUG nuevo
  `NR_DEMO_FOR=n` (con `NR_DEMO=1`): el piloto suelta el mando a los n s y la partida acaba con puntos (con 0 no se envía).
  - Verificado: build, `GamesLanguage`, y en iPhone 18 Pro (simulador) `GCSUBMIT kuizzy.arcade.leaks.phone 13` al perder.
  - **Falta:** la tabla no sale hasta que vaya en un envío a revisión de la App Store junto con una versión (como las 27 de
    la 1.1: `asc review items-add` con `gameCenterLeaderboardVersions`). Sin verificar con cuenta real. Marcianitos del
    iPhone sigue sin tabla.
- 2026-12-13 (3) — **Game Center: tabla de Marcianitos del iPhone; título más grande en la exterior del Duo.** Pedidos de Josu.
  - Tabla `kuizzy.arcade.aliens.phone` (ASC `6a66f785-de87-4725-9472-6e2b7e618bdf`; «Marcianitos (iPhone) · récord» /
    «Martians (iPhone) · best»), aparte de la del reloj. `GameCenterBoards.phoneAliens`; `AliensGame` la envía al perder.
    Ya son 29 (`Tests/GamesLanguage`). Verificado en simulador con el piloto: `GCSUBMIT kuizzy.arcade.aliens.phone 1665`.
    **Falta lo mismo que en Goteras:** sale con el próximo envío de una versión a revisión.
  - Rótulo de la columna (`pzGameTitle`): 17 pt seminegrita → 22 pt negrita. Visto en captura en la exterior (Sopa,
    Sabueso con «La noche de Asuán», Autodefinido, Laberinto, Decoder): cabe entero bajo los botones.
- 2026-12-14 — **Portada: con el Duo cerrado, la cabecera va a la columna.** Pedido de Josu («mueve eso ahí», con captura).
  `PuzzlesScreen` lee el eje de la barra (`PZBarAxisReader`); en la raíz de pestaña con barra vertical muestra la barra
  (antes oculta) con ajustes y «+» arriba (`.topBarTrailing`, en blanco) y «Juegos» al pie (`pzGameTitle`), y quita
  `tabHeader`: la lista sube ~110 pt. Se pierde el saludo («Buenos días») en ese modo; la racha sigue en la línea de la
  fecha. Comprobado: el entorno da el eje aunque la barra esté oculta (si no, nunca se mostraría).
  - Verificado en captura: exterior (Duo temporal, borrado), 669×951 y 402×785 sin cambios. Sin verificar en el Duo real
    ni con VoiceOver.
- 2026-12-14 (2) — **Clasificaciones en la portada, no en Ajustes.** Pedido de Josu («no escondida en ajustes»).
  Botón trofeo (`leaderboardButton` en `PuzzlesScreen`) delante del engranaje: en la cápsula de `tabHeader` y, con el Duo
  cerrado, como primer `ToolbarItem` de la columna. La sección «Game Center» de `QuizzySettingsView` desaparece; su
  aviso «Inicia sesión en Game Center» se mueve a `PuzzlesScreen` y su pie (cambio a las 7:00) pasa a `accessibilityHint`.
  - Verificado: build iOS, `Tests/FreeTier` y `Tests/GamesLanguage` en verde, capturas en iPhone 18 Pro y en la exterior
    de un Duo temporal (borrado): caben los tres botones. Sin verificar: que abra las clasificaciones (en el simulador no
    hay sesión de Game Center), el Duo real y VoiceOver.
- 2026-12-14 (3) — Workflow «Build» de GitHub Actions desactivado (ver «Identidad en App Store Connect»).
- 2026-12-14 (4) — **TestFlight público y versión 1.2 ENVIADA a revisión** (20:11 UTC, envío `f21fade1-04e3-4654-af03-2a58b60c92cd`,
  `WAITING_FOR_REVIEW`). Pedido de Josu («lanza también el público. Y al app store»).
  - «External TestFlight Build» con `main` en `1c0b923` → **build 134** (VALID), añadido a «Internal» y «Público» con
    `--submit`: interno y externo `IN_BETA_TESTING` al momento. Etiqueta **`v1.2`** en `1c0b923`. (El 133 es el interno.)
  - Versión 1.2 (`e17edbf4-a00c-4857-99d7-01ae9d1572b0`) creada con `asc versions create --copy-metadata-from 1.1.1
    --exclude-fields whatsNew` (descripción, palabras clave, URLs y texto promocional copiados; las capturas se heredan
    solas), publicación automática (`AFTER_APPROVAL`). «Novedades» nuevas en es-ES, es-MX y en-US.
  - El envío lleva la versión y las 2 tablas nuevas (versiones de tabla `a74e1795…` Goteras iPhone y `04dddebd…`
    Marcianitos iPhone; los ids salen de `GET /v2/gameCenterLeaderboards/{id}/versions`, `asc` no tiene ese comando).
  - Notas de revisión reescritas: trofeo de la portada (ya no «Ajustes → Clasificaciones»), sensor del laberinto de bola,
    y la compra se llama «Kuizzy Complete» (antes decían «Kuizzy Full»).
  - **Pendiente/sin tocar:** la descripción de la tienda sigue diciendo «Doce pasatiempos» y no nombra Sudoku ni el
    laberinto de bola. Sudoku no tiene tabla de Game Center (no está en `timedDaily`).
- 2026-12-15 — **Anygram: una palabra completada con letras reveladas no contaba y la partida no acababa nunca.** Josu: «cuando
  una palabra se forma entera a partir de letras extra, no te la da como completa». Causa (leída en el código): solo `submit()`
  marcaba palabras encontradas; las letras gratis (cada 3 extras) y las pagadas solo pintaban casillas. Si la última palabra
  quedaba entera así, ya no había casilla oculta (la bombilla «Revelar letra» se desactivaba) y deslizarla era la única salida.
  - Arreglo: `AnygramPuzzle.wordsCompleted(shown:found:)` (en `PuzzleModels.swift`, compartido con el reloj) devuelve las
    respuestas con todas sus casillas a la vista (reveladas + cruces). `absorbCompletedWords()` en `AnygramGame` y en
    `WatchAnygramView` las da por encontradas y termina si eran las últimas; se llama tras revelar una letra (gratis o
    pagada), tras encontrar o revelar una palabra (los cruces pueden completar otra) y al abrir la partida, para
    desatascar las ya guardadas. No suma penalización ni avisa con toast: el tablero y el contador lo muestran.
  - Test: 4 comprobaciones nuevas en `Tests/GamesLanguage/word_checks.swift` (modo `english`). Verificado: build iOS con el
    reloj, `GamesLanguage` `all` y `spanish-anygram`. **Sin verificar:** jugándolo (ni simulador ni iPhone/reloj): que una
    partida atascada se cierre sola al reabrirla y salga la hoja de resultado.
- 2026-12-15 (2) — **Versión 1.2.1 ENVIADA a revisión** (22:21 UTC, envío `50884426-6b4b-441e-9d5b-ed1f50e13149`, `WAITING_FOR_REVIEW`).
  Pedido de Josu (la 1.2 ya estaba en la tienda). Solo lleva el arreglo de Anygram de la entrada anterior. **Build 138**
  («External TestFlight Build», `37e47a3`, VALID; NO añadido a los grupos de TestFlight). Etiqueta **`v1.2.1`**. Versión
  `f56f4922-2bb4-4261-80b7-2eef66f249e5`, copiada de la 1.2 sin «Novedades» (nuevas en es-ES, es-MX y en-US),
  publicación automática. Notas de revisión: línea nueva sobre la 1.2.1 delante de las de la 1.2.
- 2026-12-16 — **Fuera el Autodefinido: queda solo «Crucigrama», grande los domingos.** Josu: «Autodefinido y crucigrama son muy
  parecidos. Deja solo crucigrama. De vez en cuando, en lugar de un mini, uno no mini con más palabras». Versión **1.3**.
  - El «Autodefinido» no era un autodefinido (definiciones en casillas): era un crucigrama disperso (`ProceduralPuzzleGenerator
    .crossword`) en la misma vista que el mini. `.crossword` sale de `PuzzleKind.allCases` (se sigue decodificando; las partidas
    guardadas abren igual). `.minicross` pasa a llamarse **«Crucigrama» / «Crossword»**. Catálogo: 12 en español, 11 en inglés.
  - **Grande:** `MiniCrosswordGenerator.bigShapes`, 4 formas de 9×9 (27–30 palabras de 3 a 5 letras; el mini da 10–16). Buscadas
    al azar con un script (simétricas, sin casillas huérfanas, conexas) y medidas con el generador real: 36 candidatas, 4
    elegidas, **160/160 llenas** (40 semillas cada una), < 0,1 s en el Mac con -O. Salen en el diario de los **domingos en español**
    y en «Jugar otro» cuando `seed % 5 == 0` (también solo español). En inglés no: el banco tiene 87 palabras.
  - **Bug viejo arreglado de paso:** las formas «por día de la semana» usaban `dayIndex % 7`, pero `dayIndex` 0 es el 1/1/2026,
    JUEVES: iban desfasadas 4 días (el 7×7 «del domingo» salía los jueves). Ahora `MiniCrosswordGenerator.weekday(dayIndex:)`.
    El diario de hoy no cambia (está en `PuzzleSnapshotStore`); a partir de mañana cada día tiene la forma que dice el comentario.
  - Vista (`CrosswordGame`, `gameKind`): título, reglas, bombilla y «Jugar otro» del mini eran los del Autodefinido (el mini
    ofrecía «Jugar otro Autodefinido»). Ahora salen del tipo real. Los tiempos se siguen guardando como `.crossword` (Game Center
    y medias, sin cambios). El texto de compartir decía «NewsRaider»: ahora «Kuizzy» (solo aquí; Hashtag, Anygram, Laberinto,
    Sopa y el genérico siguen diciendo «NewsRaider», sin tocar). Regla nueva del crucigrama (es). Gancho DEBUG `NR_CROSS_BIG=1`.
  - Game Center: las tablas del Autodefinido (`kuizzy.daily.crossword.*`) quedan sin uso; la del mini se llama todavía «Mini
    crucigrama» en ASC (no renombrada).
  - Verificado: `GamesLanguage` (`all`, `fingerprint`, `spanish-wide`, comprobaciones nuevas del grande y del día de la semana),
    las demás suites (`Squadron` falló 1 vez, la intermitente de siempre; 43/43 al repetir), build iOS, capturas en iPhone 18 Pro
    del 9×9 (cabe sin desplazar), del mini y de la portada («0 de 12»). **Sin verificar:** jugar el grande con el dedo; si el
    grande es demasiado largo o difícil; el 9×9 en la exterior del Duo y en apaisado; inglés.
  - ~~Pendiente para la ficha de la tienda~~: hecho el 2026-12-17 (entrada de ese día).
- 2026-12-16 — Build 138 (1.2.1) añadido al grupo «Público», pero Apple rechaza la revisión beta: «This version and prior versions
  are closed for beta review submission» (la 1.2.1 está en revisión de la App Store). No llega a los testers externos.
- 2026-12-17 — **1.3 en TestFlight público y ficha de la 1.3 preparada (SIN enviar a la tienda).** Pedido de Josu («lanza el
  externo de la 1.3 al grupo Público. Y arregla la description y la captura del AppStore»).
  - La 1.2.1 ya estaba aprobada y en la tienda (`READY_FOR_SALE`): lo del build 138 en «Público» queda sin objeto.
  - «External TestFlight Build» con `main` en `c5fca1c` → **build 142** (VALID), notas «Qué probar» es-ES/en-US, añadido a
    «Internal» y «Público» con `--submit`: interno `IN_BETA_TESTING`, externo `WAITING_FOR_BETA_REVIEW` (1.º de la 1.3).
  - **Versión 1.3 creada en ASC** (`060cb54f-fba9-4ec3-8079-9b26c29790c8`, `PREPARE_FOR_SUBMISSION`, publicación automática,
    copiada de la 1.2.1 sin «Novedades»). SIN build asociado y SIN enviar (Josu no lo ha pedido). Para enviarla: asociar el
    142 (o uno posterior del workflow externo) y crear el envío.
  - **Textos** (fuente nueva `metadata/version/1.3/`, subidos con `asc metadata push --app 6835185679 --version 1.3
    --platform IOS --dir metadata`): fuera «Mini crucigrama, Autodefinido» → «Crucigrama: mini cada día y grande los
    domingos»; añadidos Sudoku y el laberinto de bola (pendiente desde la 1.2); en inglés «KUIZZY FULL» → «KUIZZY COMPLETE»
    (el nombre real de la compra). «Doce pasatiempos» vuelve a ser cierto (12 en español). Palabras clave: «autodefinido» →
    «sudoku» (es-ES) / «crucigrama» (es-MX); en-US «brain» y «riddle» → «sudoku» (límite de 100). «Novedades» es-ES/es-MX/en-US.
  - **Capturas**: rehechas la 2.ª (portada: salía la tarjeta «Autodefinido») y la 7.ª (era el Autodefinido; ahora el 9×9 en
    español con «CRUCIGRAMA · Mini cada día, grande el domingo» y el mini en inglés con «CROSSWORD · A fresh grid every
    day»), en iPhone 6,9" e iPad 13", es-ES y en-US (8 ficheros). Se borraron solo esas dos de cada juego, se subieron las
    nuevas y se reordenó; las otras 7 son las de siempre (no se re-subieron para no recomprimirlas). Comprobado por suma de
    control que las 8 de ASC son las nuevas y que los 4 juegos tienen 9 en orden, `COMPLETE`.
  - `Tools/ficha/` actualizado: el crucigrama se captura con `NR_CROSS_BIG=1` en español y `NR_GAME=minicross` en inglés;
    `compose.py` sin la entrada `crossword`; `enmarcar.sh` con `minicross` en el orden.
  - **El crucigrama en inglés es SIEMPRE un 4×4** (`EnglishPuzzleLexicon.crossword`: las 60 semillas probadas dan 4×4, 8
    palabras). La captura lo enseña tal cual; en el iPad se ve pobre. No tocado.
  - Capturas sacadas en un iPhone 18 Pro y un iPad Pro 13" TEMPORALES (borrados): el iPhone 18 Pro compartido lo estaba usando
    otra sesión (Printables, con `xcodebuild` en marcha) y no se tocó.
  - **Sin verificar:** la ficha vista en la tienda (no se ve hasta publicar la 1.3); que Apple apruebe la revisión beta del 142.
- 2026-12-17 (2) — **Versión 1.3 ENVIADA a revisión** (06:29 UTC, envío `298c8040-fab0-4470-8321-e25fc41e56df`, `WAITING_FOR_REVIEW`).
  Pedido de Josu. **Build 142** (`c5fca1c`) asociado a la versión `060cb54f…`; publicación automática. Etiqueta **`v1.3`**.
  `asc validate`: 0 errores. Notas de revisión (detalle `26160d0c-95ef-47e5-a3c7-ff61f24a5c91`): la línea de la 1.2.1 pasa a
  explicar la 1.3 (crucigramas unidos, grande de 9×9 los domingos en español) y menciona que incluye el arreglo de Anygram.
  Sin tablas de Game Center nuevas en el envío (las del Autodefinido quedan sin uso, no se borran).

- 2026-12-19 — **Portada: tarjetas con el acabado de cristal de las fichas del icono.** Josu: «ese acabado como cristal que
  tienen [las fichas del icono], ¿puedes darles ese toque a los cuadrados que contienen los nombres de los juegos?».
  - `PuzzleDesignSystem.swift` (sección «Cristal de las fichas del icono»): `.pzGlassCard(tint, radius:)` = marino con un tinte
    del 14 % del color del juego en degradado, franja de brillo en la mitad de arriba (`PZGloss`), borde que brilla arriba y
    oscurece abajo, y sombra. `PZCandyTile` = ficha cuadrada de color pleno con el mismo acabado y símbolo en blanco.
  - Aplicado en `PZFeaturedCard`, `PZGameCard` y `PZArcadeCard` (antes `.pzCard` plana e icono en círculo lavado). `.pzCard`
    sigue igual para el resto. Esto deja sin efecto «portada y tarjetas siguen planas» (2026-11-17).
  - **Decisión mía:** el color pleno de caramelo va en la ficha del icono de cada tarjeta, no en la tarjeta entera (doce
    tarjetas saturadas recargaban la portada y se leían peor). Primer intento con tinte del 20 %: en la destacada salía terroso.
  - Verificado: build iOS, `GamesLanguage --mode all`, `FreeTier`, capturas de la portada en iPhone 18 Pro (pagado y sin pagar).
    **Sin verificar:** tarjetas con candado y las de Arcade (bajo el pliegue, sin captura; mismo código), iPad, exterior del
    Duo, iPhone real y fluidez del desplazamiento con las sombras.
- 2026-12-19 (2) — **Interruptor «Tarjetas de color» en Ajustes → Portada.** Josu: «ponlas enteras de color, como las fichas. Con un
  switch en ajustes. Quiero verlo yo». `@AppStorage(PZCardStyle.candyKey)` = `home.candyCards`, **apagado por defecto** (se ve
  el cristal sobre marino de la entrada anterior). Encendido: `.pzGlassCard(…, candy: true)` rellena la tarjeta con el color del
  juego (mismo brillo y borde que `PZCandyTile`), textos en blanco (`PZCardStyle.ink/secondary/tertiary`), icono en ficha de
  cristal blanco (`PZCandyTile(frosted:)`, la de color se perdería), insignias de estado en blanco (`PZStateBadge(onColor:)`;
  «Hecho» en coral sobre coral no se leería) y «Jugar» de la destacada en cápsula blanca.
  - Verificado: build iOS, `GamesLanguage --mode all`, `FreeTier`, captura de la portada encendida en iPhone 18 Pro.
  - **Sin verificar:** el interruptor en Ajustes (sin captura: el simulador no toca), insignias «En curso»/«Hecho» y candados
    en color (no salían en la captura), Arcade, iPad, Duo. Ojo: en los colores claros (Palabro, Anygram turquesa) el blanco
    tiene poco contraste; si se queda este estilo, oscurecer esos fondos o poner sombra al texto.
- 2026-12-19 (3) — **Versión 1.3.1** (`MARKETING_VERSION` en `project.yml` y `.pbxproj`; iPhone y reloj dicen 1.3.1 en el
  Info.plist del build). Josu: «la 1.3 ya está cerrada». Los builds 147 y 149 (cristal y tarjetas de color) salieron como 1.3
  con el tren ya cerrado: los que valen son los de 1.3.1. Al cambiar de versión, subir `MARKETING_VERSION` ANTES de lanzar.
- 2026-12-19 (4) — **Acabado de caramelo de verdad** (Josu: «no es así, es más caramelo el brillante acabado que busco»).
  Mirando el icono de cerca, lo que faltaba: color VIVO casi liso (la paleta «Noche» es apagada), canto con grosor, bisel
  acolchado, filo de luz arriba y media luna de brillo húmedo. Todo en `PZCandySurface` (`PuzzleDesignSystem.swift`), que usan la
  ficha del icono (`PZCandyTile`, en los dos modos) y la tarjeta con «Tarjetas de color» encendido. `Color.candy` sube saturación y
  brillo (HSB: s·1,25+0,05 hasta 0,9; b·1,08+0,06 hasta 0,96); con s·1,35+0,08 Trocitos salía rojo puro, más chillón que el coral
  del icono. En modo color el texto lleva sombra suave (como la K). Verificado: build, `GamesLanguage --mode all`, `FreeTier`,
  capturas encendido y apagado en iPhone 18 Pro. **Sin verificar:** los demás colores (solo se ven Trocitos, Sopa, Laberinto y
  Palabro), candados/insignias, Arcade, iPad, Duo, y fluidez al desplazar (cada tarjeta lleva desenfoques y dos sombras).
  Idea de Josu pendiente: pedir los rectángulos a ChatGPT/Codex como imagen (ver respuesta de ese día).
- 2026-12-19 (5) — **PRUEBA, rama `prueba/caramelo-codex` (sin fusionar): fichas de caramelo dibujadas por Codex.** Idea de Josu.
  Encargo en `Tools/candy-art/BRIEF.md` (Trocitos, sin símbolo, ficha cuadrada y tarjeta 3:1, pensada para 9 partes);
  `codex exec -s workspace-write -C Tools/candy-art "Lee BRIEF.md…"` las dejó en la carpeta en ~2 min, con alfa real PERO con halo
  rojo alrededor de la tarjeta y motas sueltas en la ficha (pese a pedir lo contrario). `Tools/candy-art/slice.swift`
  (`swiftc -O`; `slice <in> <out> <alto_px>`) limpia (alfa < 150 fuera), recorta y reduce. Recursos `Candy/candy-trocitos-*`.
  Se ven solo en DEBUG con `NR_CANDY_IMG=1` y solo en Trocitos (`PZCardStyle.art`); la tarjeta va con `capInsets` 26/30/20/30.
  - Resultado (capturas en `Quizzy-20261114/shots-caramelo/`): la **ficha pequeña de Codex gana** (bisel acolchado de verdad;
    la del código tiene un canto que parece otra capa debajo). La **tarjeta grande de Codex pierde**: el grano de la imagen se
    estira en rayas verticales y el brillo de arriba queda en una franja fina. Pendiente de que Josu elija.
- 2026-12-20 — **Fichas de caramelo de Codex en todos los juegos; tarjeta de color con bisel integrado.** Josu: «sí, encarga las
  fichas de todos los colores a Codex». Cierra la prueba de la entrada anterior (fuera `NR_CANDY_IMG` y la tarjeta de imagen).
  - 14 fichas más (`Tools/candy-art/BRIEF-colores.md`, referencia `trocitos_tile.png`, un color por juego/arcade, ya pasado por
    `Color.candy`). Recursos `Candy/candy-<rawValue>` (168 px = 56 pt @3x, 592 KB en total) para los 12 juegos y los 3 arcades
    del iPhone; `PZCardStyle.art(id)` = `"candy-\(id)"` y `PZCandyTile` dibuja la de código si falta el recurso.
  - **Tropiezo, para no repetirlo:** `codex exec … -i img "encargo"` se quedó 4 h colgado en «Reading prompt from stdin»: `-i`
    admite varias imágenes y se tragó el encargo como otra. Poner el encargo ANTES de `-i` y `< /dev/null`. Codex hizo además un
    commit por su cuenta (las PNG y una nota suelta al final de este fichero, sustituida por esta entrada).
  - Aliens vino sobre magenta: `Tools/leaks-art/key.swift` y luego `slice.swift`. Las demás, solo `slice.swift`; ninguna tenía
    motas que movieran el recorte. Palabro tiene un cuadro interior algo más oscuro (se nota poco a 44 pt).
  - `PZCandySurface` (tarjeta con «Tarjetas de color» y ficha de respaldo) rehecha sin el canto desplazado, que parecía otra capa:
    bisel acolchado ancho (`strokeBorder` desenfocado, claro arriba-izquierda y oscuro abajo-derecha), oscurecido interior abajo,
    media luna de brillo y filo de luz arriba.
  - Verificado: build, `GamesLanguage --mode all`, `FreeTier`, hoja de contactos de las 15 sobre marino y capturas de la portada
    con el interruptor apagado y encendido en iPhone 18 Pro (`Quizzy-20261114/shots-caramelo/fichas-codex-*.png`). **Sin
    verificar:** las tarjetas bajo el pliegue (solo se ven Trocitos, Sopa, Laberinto y Palabro; el resto, en la hoja de
    contactos), candados e insignias, iPad, Duo, iPhone real y fluidez al desplazar.
- 2026-12-20 (2) — **Fichas de caramelo v2: brillo suave y colores más saturados.** Josu, señalando el borde de arriba de una
  ficha: «esta zona queda rara». Las 15 de la entrada anterior tenían arriba tres franjas rectas (filo blanco, banda oscura y
  franja pálida de bordes duros que acaba de golpe): parecía una tapa encima. Venía de la referencia `trocitos_tile.png`.
  - Pedidas a Codex dos Trocitos nuevas (`BRIEF-brillo.md`, `BRIEF-brillo-v3.md`): v2 con un solo brillo redondeado que sigue
    las esquinas, y v3 con ese brillo casi blanco. **Josu eligió la v2** (`trocitos_tile_v2.png`) «pero los colores un poco más
    saturados». Las otras 14 con la v2 de referencia en `Tools/candy-art/v2/` (`BRIEF-colores-v2.md`). Ojo: ese encargo
    heredaba «same top specular line» del primero, contradictorio; se paró y se corrigió antes de que generara nada.
  - Saturación aplicada por mí, no por Codex (no clava los tonos): `Tools/candy-art/sat.swift` (`sat <in> <out> <factor>`,
    `CIColorControls`). **115 % en todas menos Marcianitos y Anygram (100 %)**, que se iban a verde fosforito y cian puro.
    Probado en Trocitos: 130 % ya tira a naranja y 145 % satura y se come el volumen. Sabueso y Palabro apenas cambian (poca
    saturación de partida). Crucigrama y algo Palabro tienen una mancha más oscura en el centro (poco visible a 44 pt).
  - Proceso: `slice` a 168 px y luego `sat`. Hojas de contacto y capturas en `Quizzy-20261114/shots-caramelo/fichas-v2-*`.
  - Verificado: build, `GamesLanguage --mode all`, `FreeTier`, capturas de la portada en los dos modos en iPhone 18 Pro (con
    zoom a la ficha de Trocitos: sin franjas, símbolo legible). **Sin verificar:** lo mismo que la entrada anterior (tarjetas
    bajo el pliegue montadas, iPad, Duo, iPhone real). La tarjeta grande de color sigue dibujada por código con su propio
    brillo arriba: Josu no la ha comentado.
- 2026-12-20 (3) — **Tarjetas de color dibujadas por Codex** (con «Tarjetas de color» encendido). Josu: «pídele también a Codex la
  tarjeta grande con ese brillo» y «luego haz merge, commit y push».
  - Encargo `Tools/candy-art/BRIEF-tarjetas-v2.md`: dos tarjetas de Trocitos del material de `trocitos_tile_v2.png`, ya con la
    proporción real (destacada 1,19:1, lista 5,1:1, medidas en captura) para no estirarlas en alto, lisas y con el brillo igual de
    lado a lado. Codex las generó y luego, por su cuenta, igualó las columnas del centro y redibujó las esquinas (radio 104 px).
  - **Los demás colores NO son de Codex:** `Tools/candy-art/recolor.swift` (`recolor <tarjeta> <ficha> <out>`) recolorea la
    tarjeta coral con el color de la ficha de cada juego (HSB: tono de la ficha, saturación y brillo escalados según una zona lisa
    de cada una; hacia el blanco el brillo no se escala, si no los reflejos salían grises en Sopa y Palabro: visto y corregido).
    Motivo: 27 imágenes a Codex = horas y cada una con su tono; así coinciden con las fichas.
  - Recursos `candy-<id>-hero` (12 juegos; cualquiera puede ser la destacada) y `candy-<id>-row` (12 + 3 arcades), @3x a 307 y
    72 pt de alto. `PZCardStyle.cardArt(id, hero:)`; `.pzGlassCard(…, art:)` las pinta con `capInsets` 27/62 (solo se estira el
    centro). Sin imagen, sigue `PZCandySurface`. El catálogo `Candy` pasa a 3,2 MB.
  - Verificado: build, `GamesLanguage --mode all`, `FreeTier`, hojas de contacto de las 27 (`shots-caramelo/tarjetas-*-recoloreadas.png`)
    y capturas en iPhone 18 Pro encendido y apagado (`tarjetas-codex-app-*.png`; apagado no cambia). **Sin verificar:** las tarjetas
    bajo el pliegue montadas (vistas solo en hoja de contacto), tarjetas más altas de lo normal (letra grande, `capInsets` estiran
    el centro en vertical), iPad y Duo (más anchas: se estira el centro, liso), contraste del texto blanco en Anygram y Palabro.
- 2026-12-20 (4) — **Crucigrama grande (9×9) TODOS los días en español.** Josu, el domingo con el grande delante: «que sea de este
  tamaño todos los días». `MiniCrosswordGenerator.isBig` = español siempre; «Jugar otro» en español también siempre grande (antes
  una de cada cinco; decisión mía, por coherencia con el diario). Inglés sin cambios (mini; su banco no llena el 9×9).
  - Red nueva en `daily`: si ninguna forma grande se llenara, sale el mini del día de la semana (antes devolvía nil).
  - Medido (harness de `Tests/GamesLanguage` con un `main` propio, Mac -O): 730 días seguidos → 730 grandes, 0 minis, 0 vacíos,
    0,023 s de media y 0,21 s el peor; 400 semillas de «Jugar otro» → 400 grandes, 27–30 palabras.
  - Textos: subtítulo «Rejilla grande de 9×9 cada día» y regla nueva (es). Test de `GamesLanguage` reescrito (una semana entera
    grande, inglés mini). Los tiempos se guardan como `.crossword` (referencia 32 s por palabra ≈ 15 min): sin tocar.
  - Verificado: `GamesLanguage` (`all`, `fingerprint`, `spanish-wide`), `FreeTier`, build. Sin captura: el tablero es el mismo 9×9 ya
    capturado el 2026-12-16. **Sin verificar:** jugarlo a diario (si cansa), y el diario de mañana en un iPhone real.
  - **Pendiente para la ficha de la tienda:** la descripción de la 1.3 dice «mini cada día y grande los domingos» y la captura 7
    «Mini cada día, grande el domingo»: cambiarlas en la próxima versión que se envíe.
- 2026-12-20 (5) — **Juegos siempre en español; el idioma elegido solo cambia la interfaz.** Josu: «quita el inglés, dejando la
  interfaz». Motivo (visto en el código): el inglés de los juegos era de juguete — Palabro con 36 respuestas, crucigrama siempre
  4×4 de 87 pistas, Hashtag con 4 tableros, Anygram lista fija, sin Trocitos — y era lo que salía por defecto con el iPhone en
  inglés (`AppLanguage.resolve`: si no es español, inglés), justo el caso típico de un hispano en EE. UU.
  - `AppLanguage.current` = idioma de la INTERFAZ (sin cambios); nuevo `AppLanguage.puzzles` = `.spanish` siempre, usado para
    generar, guardar progreso, estadísticas, catálogo del día y Game Center (`PuzzlesScreen`, `PuzzleStats`, `PuzzleModels`,
    definiciones de `PuzzleDesignSystem`, `QuizzyWatchApp`). Teclados con Ñ y textos de los misterios ya salían del id del puzle
    (`en-…`): no se tocan. Ajustes: la sección pasa a «Idioma de la app» con pie «Los juegos son siempre en español».
  - ~~Generadores y bancos en inglés SIGUEN en el código~~: borrados el 2026-12-22 (entrada de ese día).
  - Efecto en quien tenía el iPhone en inglés: pasa a jugar los diarios españoles; su progreso, racha y estadísticas del día en
    inglés (claves con `en`) quedan guardados pero ya no se muestran. Las 7 clasificaciones diarias `.en` de Game Center quedan
    sin uso (no se pueden borrar una vez publicadas).
  - Tests: `GamesLanguage` reescrito en `catalogProgressChecks` y `progressChecks` (interfaz EN → día español de 12, progreso
    español intacto; los datos `en-` siguen separados si se piden a mano).
  - Verificado: `GamesLanguage` (`all`, `fingerprint`, `progress`), `FreeTier`, `Trocitos`, `Sudoku`, `Arrows`, build iOS con el
    reloj; capturas con la interfaz en inglés en iPhone 18 Pro (`Quizzy-20261114/shots-idioma/`): portada «0 of 12» con Snippets,
    Palabro con teclado español y Ñ. **Sin verificar:** el reloj en inglés (solo compilado), los misterios y el crucigrama con la
    interfaz en inglés (contenido en español, reglas en inglés), VoiceOver. **Pendiente:** ficha en-US de la tienda (dice que
    son juegos en inglés y sus capturas lo muestran) y renombrar «Mini crucigrama» en ASC; ambas con la próxima versión.

- 2026-12-20 (6) — **Flotilla sustituye a Hashtag; Sudoku sombrea las líneas de todos los números iguales.** Josu: «hundir la
  flota con tablero pequeño, 5 rondas como mucho, islas que cambian y condicionan dónde van los barcos» → «sí, hazlo así
  sustituyendo a Hashtag». Hashtag era el juego más flojo (intercambiar letras de cuatro palabras de 5; 124 plantillas).
  - **Reglas** (diseño propio, género hundir la flota): mar 7×7 con 2–4 islas (1–2 casillas); flota 3-2-2-1 en línea recta, sin
    tocarse ni en diagonal y fuera de las islas; en el borde, casillas de barco por fila y columna. 5 rondas de hasta 3 disparos,
    revelados al pulsar «Disparar» (agua / tocado / hundido); alrededor de un hundido se marca agua solo. Gana quien toque las 8
    casillas; puntuación = disparos (mín. 8). Mantener pulsado apunta «agua» a mano (nota, se guarda en `fill`).
  - **Generador** (`FleetModel.swift`, sin UI): reintenta hasta que las pistas dejen **3…16 flotas posibles** (las pistas solas
    no bastan: hay que disparar) y un jugador automático voraz (`FleetSolver.autoplay`: cada ronda dispara a las casillas que más
    flotas posibles comparten) la hunda en **≤ 4 rondas** (1 de margen). Medido en 300 semillas: 66 % en 3 rondas, 34 % en 4;
    1,2 ms de media, 6 ms el peor (Mac, -O). Con 2…12 flotas salía 72 % en 3: se subió el mínimo a 3 para que importe dónde se
    dispara. Sin idioma (id `fleet-<semilla>`, sal 307). Test: `python3 Tests/Fleet/run.py` (17 comprobaciones).
  - Vista `FleetGame.swift` (iPhone; el reloj no la tiene). Hereda el color y las fichas/tarjetas de caramelo de Hashtag
    (`candy-fleet*`, renombradas). Hub: «En curso · ronda n de 5» / «Hecho · n disparos» / «Hecho · se escapó la flota».
    Ganchos DEBUG: `NR_GAME=fleet`, `NR_FLEET_ROUNDS=n` (n rondas del jugador automático, sin guardar), `NR_FLEET_MARK=1`.
  - **Hashtag borrado** (`HashtagPuzzle`, banco y vista); queda `case .hashtag` para decodificar. `AnyPuzzle.h` → `.b(FleetPuzzle)`.
    Su tabla de Game Center sigue en `timedDaily` (existe en ASC) pero ya no recibe puntos. `Tools/lexicon/hashtag.py` sin uso.
  - **Game Center:** `kuizzy.daily.fleet` creada por API (ASC `6914c721-d06f-42e3-8b95-edb74d5458fa`; entero, menor es mejor,
    diaria a las 06:00 UTC desde el 21/12, rango 8–15; «Flotilla · hoy» / «Fleet · today», sufijo disparos/shots). Solo se envía
    al ganar el diario. **Falta:** que vaya en el próximo envío de versión (`gameCenterLeaderboardVersions`). Ya son 30 ids.
  - **Sudoku:** con una casilla con número seleccionada, el sombreado es la unión de fila, columna y caja de TODAS las casillas
    con ese número (antes solo de la seleccionada). Gancho DEBUG nuevo `NR_SUDOKU_SELECT=v` (con `NR_SUDOKU_FILL`).
  - Verificado: build iOS con el reloj; `Fleet` 17/17, `GamesLanguage` (`all`, `fingerprint`, `spanish-wide`), `FreeTier`,
    `Sudoku` 46/46; capturas en iPhone 18 Pro (`Quizzy-20261114/shots-flotilla/`: a mitad con objetivos marcados, ganada;
    `shots-sudoku/sombreado-numero.png`). **Sin verificar:** jugar con el dedo (marcar, pulsación larga, la animación del
    revelado y la hoja de resultado), perder (el jugador automático siempre gana; el contorno rojo de los barcos que quedan
    solo está en código), la tarjeta de Flotilla en la portada (bajo el pliegue), iPad/Duo, VoiceOver, y si la dificultad
    divierte a una persona. **Pendiente para la ficha de la tienda:** la descripción (es-ES, es-MX, en-US) nombra Hashtag.
- 2026-12-20 (7) — **Flotilla: fondo azul mar.** Josu: «no me gusta la combinación del azul del mapa con el degradado que empieza
  en amarillo». El fondo de cada juego se tiñe con su color y Flotilla heredó el ámbar de Hashtag. Ahora `PZGameBackdrop` usa
  `FleetGame.sea` (2B7FB0); el ámbar se queda en objetivos y «Disparar» (como una boya) y en la tarjeta/ficha de la portada.
  Verificado: build y captura (`shots-flotilla/fondo-mar.png`). Sin verificar: si la tarjeta ámbar de la portada choca ahora
  con el juego azul (alternativa: cambiar el color del juego y recolorear sus fichas de caramelo).
- 2026-12-20 (8) — **Sudoku marca los números equivocados; Marcianitos con marcianito pixelado; agua del cubo de Goteras rehecha.**
  - **Sudoku** (Josu: «si hay algún número mal, muéstralo»). Antes el rojo solo salía si el número se repetía en su fila,
    columna o caja; ahora `SudokuPuzzle.isWrong` = distinto de la solución (iPhone y reloj, también el aviso háptico). Regla
    reescrita. Hace el juego más fácil a propósito (pedido); si se quiere como opción, sería un interruptor. Gancho DEBUG
    `NR_SUDOKU_WRONG=1` (pone un número equivocado que no se repite). `Tests/Sudoku`: 47 (1 nueva).
  - **Marcianitos** (iPhone, tarjeta Arcade): el icono `sparkles` pasa a `PZPixelAlien`, marcianito pixelado de 11×8 de diseño
    propio (no calca ningún sprite del clásico). `PZCandyTile` lo pinta cuando el símbolo es `PZPixelAlien.symbol`.
  - **Goteras** (iPhone; Josu: «la animación del cubo, cómo se va llenando, es regulera»). Antes: una elipse sobre la boca que
    cambiaba de tamaño de golpe por tercios y apenas bajaba. Ahora el agua va recortada a la boca del cubo: con poco nivel la
    superficie queda al fondo y estrecha, y sube hasta el borde; el nivel sigue a `fill` con suavidad (≈0,3 s; vaciar algo más
    rápido), se inclina al andar, cada gota deja una onda y tres gotitas que saltan, y lleno late en rojo (antes parpadeo seco).
    Estado del dibujo en `LeaksControl` (`level`, `splash`, `lastFill`). El reloj no cambia.
  - Verificado: build, `Sudoku` 47/47, `Leaks` 16/16, `FreeTier`, `GamesLanguage all`; capturas en iPhone 18 Pro del Sudoku con un
    error (`shots-sudoku/error-rojo.png`) y de 16 fotogramas del cubo con piloto (`shots-goteras/v2-*`). El marcianito, solo
    renderizado aparte (`shots-marcianito/icono.png`): la tarjeta Arcade queda bajo el pliegue. **Sin verificar:** la animación
    en movimiento a ojo (solo fotogramas sueltos), el marcianito montado en su tarjeta, y el Sudoku del reloj (solo compilado).
- 2026-12-20 (9) — **Sudoku vuelve al sombreado de antes; tablas de Game Center de Sudoku, Elemental y Sabueso.** Josu: «Sudoku…
  igual es demasiado. Quita el sombreado, déjalo como la versión anterior, y prepara Game Center para los juegos que faltan».
  - Sudoku: sombreado solo de fila/columna/caja de la casilla elegida (se deshace el de la entrada (6)). **Los números
    equivocados en rojo se quedan** (lo leí así: lo «demasiado» era el sombreado; si se refería también al rojo, se quita
    en `SudokuGame.draw`/`WatchSudokuView`). Captura `shots-sudoku/sombreado-vuelta.png`.
  - Juegos del catálogo sin tabla eran Sudoku, Elemental y Sabueso. Creadas por API (tiempo `ELAPSED_TIME_SECOND`, menor es
    mejor, diarias desde 2026-12-21T06:00Z, sin rango): `kuizzy.daily.sudoku` (`806c2205-0eaa-473b-a9e1-01b5bd7cefbe`,
    «Sudoku · hoy»/«Sudoku · today»), `kuizzy.daily.murdle` (`b0e46e11-7f66-42f5-8697-373af4bac910`, «Elemental · hoy/today»),
    `kuizzy.daily.murdoku` (`05258d4b-1c00-40d2-b267-7a16aa77f656`, «Sabueso · hoy»/«Sleuth · today»). Sin idioma. Ya son 33.
  - **Cambio de juego no pedido:** en los dos misterios, acusar/comprobar mal suma 1 minuto (toast «· +1 min» y regla nueva).
    Sin eso, probar combinaciones a ciegas en Elemental (sin coste) ganaba la tabla por tiempo. La razón vieja para dejarlos
    fuera («se repiten el mismo día») no se sostenía: solo cuenta el diario de hoy y la primera vez.
  - Verificado: build, `GamesLanguage` (`all`, `fingerprint`, `spanish-wide`; ids nuevos), `Sudoku` 47/47, `FreeTier`. **Sin
    verificar:** que llegue un `GCSUBMIT` al terminar un Sudoku/misterio (no se puede ganar sin tocar) y nada con cuenta real.
- 2026-12-20 (10) — **Versión 1.3.1 ENVIADA a revisión** (2026-12-21 00:14 UTC, envío `58a0da99-9f92-4e3f-bcb3-3e6ba33d6848`,
  `WAITING_FOR_REVIEW`). Pedido de Josu («lanza a revisión esta versión»). Versión `85704d6a-b6ef-433a-9a8b-5ff2c08be675`
  (copiada de la 1.3 sin «Novedades», publicación automática) con el **build 172** («External TestFlight Build», `469c4fa`;
  también dado a «Internal»). Etiqueta **`v1.3.1`**. El envío lleva las 4 tablas nuevas (versiones de tabla: fleet
  `b9caf9cf…`, sudoku `7acaaf57…`, murdle `11cdee5a…`, murdoku `0338ed70…`). `asc validate`: 0 errores, 0 avisos.
  - Textos (`metadata/version/1.3.1/`): fuera Hashtag y «grande los domingos»; Flotilla y el 9×9 diario; la ficha en-US dice
    que los pasatiempos son en español (subtítulo «Spanish word & logic puzzles»; «spanish» sale de las palabras clave por
    repetir el subtítulo → «riddle»). Notas de revisión reescritas (Flotilla, tablas nuevas, +1 min en los misterios).
  - Capturas 1–8 rehechas en iPhone 6,9" e iPad 13", es-ES y en-US (la 9.ª, el reloj, se conserva): en la ficha inglesa los
    juegos salen ya en español; titulares nuevos del crucigrama («Una rejilla grande de 9×9 cada día» / «A big 9×9 grid every
    day»), «SPANISH PUZZLES» y «Guess the Spanish word». `Tools/ficha/*` actualizados (juegos siempre en español, `APP=` para
    elegir el .app, Flotilla/Sudoku en las reglas vistas). `enmarcar.sh` exige las del reloj en `raw/`: si no se rehacen, enmarcar
    a mano con `frames` y llamar a `compose.py` sin `watch` en el orden. Pillow en un venv del scratchpad (no hay en el sistema).
  - **Sin verificar:** la ficha vista en la tienda; en la captura del crucigrama en-US de iPhone se ve la isla dinámica negra
    sobre la barra de estado (queda bajo el marco); el iPad cambió de día a mitad (la portada dice domingo 20 y el resto lunes 21).
- 2026-12-21 — **Build 172 (1.3.1) al grupo «Público»** con `--submit` (pedido de Josu): externo `WAITING_FOR_BETA_REVIEW` (primer
  build externo de la 1.3.1, pasa revisión beta), interno `IN_BETA_TESTING`. Notas «Qué probar» es-ES/en-US puestas (venía sin
  ellas). Esta vez Apple aceptó la revisión beta con la misma versión en revisión de la tienda (el 2026-12-16 la rechazó, pero
  entonces la versión era anterior a la que estaba en revisión).
- 2026-12-21 — **1.3.1 aprobada y YA EN LA TIENDA**: `READY_FOR_SALE` sola, por `releaseType AFTER_APPROVAL` (no hubo que
  lanzarla a mano; sin lanzamiento por fases). Las 4 tablas nuevas de Game Center (flotilla, sudoku, elemental, sabueso) `LIVE`.
  Build 172 en «Público» seguía `WAITING_FOR_BETA_REVIEW` a esa hora.
- 2026-12-21 (2) — **«Kuizzy completo» se comparte en familia; las tablas diarias cambian a medianoche de España.** Pedidos de Josu.
  - **En familia:** IAP `6840964474` con `familySharable: true` por API (`asc iap update --id 6840964474 --family-sharable`);
    sigue `APPROVED`, sin nueva revisión. **No se puede quitar.** `StoreKit/Kuizzy.storekit` igual (`familyShareable: true`).
    Código sin cambios: `Transaction.currentEntitlements` ya incluye lo compartido (`ownershipType .familyShared`) y salir de
    la familia llega como `revocationDate` por `Transaction.updates`. La venta no menciona la familia (no se pidió).
  - **Corte diario:** los juegos cambian a la medianoche LOCAL (`PuzzleSeed.dayIndex`); las 20 tablas recurrentes iban a las
    06:00 UTC (07:00 Madrid, 08:00 en verano), así que entre medianoche y las 7 el tiempo del diario nuevo caía en la tabla del
    día anterior. Opciones planteadas: juegos a las 06:00 UTC (recomendada por mí: mismo puzle en todo el mundo), tablas a
    medianoche de España, o no enviar de madrugada. **Josu eligió tablas a medianoche de España.** `recurrenceStartDate` de las
    20 → `2026-12-21T23:00:00Z` (`asc game-center leaderboards update --id … --recurrence-start-date …`; Apple lo acepta en
    tablas ya `LIVE`, probado primero con la de Hashtag, sin uso). Pista del trofeo y comentario de `GameCenterBoards` al día.
  - Limitaciones conocidas: 23:00 UTC no sigue el horario de verano (en verano el corte es a la 1:00 en España) y en América el
    desfase pasa a la tarde (México: tabla a las 17:00, juegos a medianoche → de 17:00 a 24:00 un diario cae en la tabla del día
    siguiente). Arreglo de verdad, si molesta: que el día de los juegos sea el de la tabla (corte en UTC), no la hora local.
  - Verificado: respuesta de la API (20/20 con la fecha nueva; IAP `familySharable: true`), build iOS, `FreeTier`,
    `GamesLanguage --mode all`. **Sin verificar:** que el primer corte de las 23:00 UTC del 21/12 se vea bien en Game Center con
    cuenta real (qué pasa con la ventana en curso, que empezó a las 06:00 y se acorta), y una compra compartida en familia real.
- 2026-12-21 (3) — **9 tablas archivadas y versión 1.3.2 (nombre en inglés con «Spanish»).** Pedido de Josu.
  - **Archivadas** (`asc game-center leaderboards update --id … --archived true`; reversible con `false`): las 7 `.en`
    (wordsearch, crossword, minicross, wordle, anygram, hashtag, decoder) y `kuizzy.daily.crossword.es` (Autodefinido, sin uso desde
    el 16/12) y `kuizzy.daily.hashtag.es` (sin uso desde el 20/12). OJO, comprobado antes: el crucigrama guarda el tiempo como
    `.crossword` pero envía a `minicross.es` (`PuzzleProgress.dailyBoard`), que sigue viva. No se pueden borrar (publicadas).
  - Código: `GameCenterBoards.timedDaily` sin `.crossword`/`.hashtag`; `daily(_:language:)` devuelve nil en inglés salvo las
    tablas sin idioma; `all` = 24 ids (`Tests/GamesLanguage` lo comprueba y que no haya `.en`, hashtag ni daily.crossword).
  - **1.3.2:** `MARKETING_VERSION` en `project.yml` y `.pbxproj`. Ficha en-US: nombre «Kuizzy: Spanish Daily Puzzles» (29; «Daily
    Puzzles in Spanish» no cabía en 30), subtítulo «Word games, sudoku & mysteries» (antes «Spanish word & logic puzzles», ya
    redundante) y «sudoku» → «logic» en palabras clave (repetía el subtítulo). El nombre solo se cambia con versión nueva.
    Textos en `metadata/version/1.3.2/` y `metadata/app-info/en-US.json`. Versión ASC `fe46cc07-6b2a-45ef-915e-29d33b632bda`,
    copiada de la 1.3.1 sin «Novedades», publicación automática. Notas de revisión con un párrafo de la 1.3.2.
  - Corrección: lo «pendiente para la ficha» del 2026-12-20 (4) (crucigrama «los domingos») ya estaba hecho en la 1.3.1.
  - **ENVIADA a revisión** (2026-12-21 20:10 UTC, envío `902a4009-2317-4093-bcb9-a523b325d27e`) con el **build 179**
    («External TestFlight Build», `71ff469`, `APP_STORE_ELIGIBLE`; no añadido a grupos de TestFlight). Etiqueta **`v1.3.2`**.
    Archivar tablas no necesita ir en el envío. Verificado: build iOS (iPhone y reloj dicen 1.3.2), `GamesLanguage` (`all`,
    `fingerprint`, `spanish-wide`), `FreeTier`, respuesta de la API en los 9 archivos. **Sin verificar:** que la pantalla del
    trofeo deje de mostrarlas (sin cuenta real de Game Center) y cómo se ve el nombre nuevo en la tienda en inglés.
- 2026-12-21 (4) — **Build 179 (1.3.2) a «Público» e «Internal»** con `--submit` (pedido de Josu), con notas «Qué probar» es-ES/en-US
  (corte a medianoche, tablas quitadas, En familia). Interno `IN_BETA_TESTING`; externo `WAITING_FOR_BETA_REVIEW` (primer build
  externo de la 1.3.2, pasa revisión beta).
- 2026-12-22 — **Fuera el contenido en inglés de los juegos (versión 1.3.3).** Josu: «limpia los ficheros de inglés que ya no se
  usan» (pendiente del 2026-12-20 (5)) y «sube la versión» (la 1.3.2 está en revisión: su tren no admite builds nuevos).
  - Borrado: `EnglishPuzzleLexicon.swift` (bancos, pistas, crucigrama 4×4 fijo, Trocitos fijo), `MurdlePuzzle.englishThemes`,
    las pistas inglesas de Elemental y Sabueso (`clueText`, `objectPhrase`, muebles), los 4 Anygram fijos en inglés y las ramas
    `en-` de Palabro (teclado, pistas, definición), Anygram (diccionario, tope de alto), crucigrama, `PZDefinitionView`,
    `PZDictionary` y las vistas del reloj. Los generadores pierden el parámetro `language:` (Trocitos, Sopa, autodefinido,
    crucigrama, Palabro, Anygram, Elemental, Sabueso); `MiniCrosswordGenerator.isBig` desaparece (siempre grande).
  - **Se queda a propósito:** `PuzzleLanguage.english` y `AppLanguage.text` (idioma de la INTERFAZ); las claves `en|`/`en-` de
    progreso, estadísticas, instantáneas y Game Center (leen datos guardados; `dailyID(…language: .english)` sigue dando
    `en-…`); `PuzzleKind.offered(in:)`; el `t(es, en)` de las vistas de Elemental y Sabueso (textos de botones y avisos,
    hoy siempre en español porque siguen a `puzzle.language`; si deben seguir a la interfaz es otra decisión, no tocada);
    y `DecoderGame.make(spanish:)`.
  - `Tests/GamesLanguage`: el modo `english` prueba ahora Anygram sobre el puzle español embebido (`AnygramDefault`) y la
    lógica de Elemental/Sabueso solo en español. **Comprobado que no cambia ningún puzle:** huella del modo `fingerprint`
    idéntica en `main` y en la rama (6 semillas: sopa, Trocitos, autodefinido, crucigrama, diario, Anygram, Palabro). Elemental y
    Sabueso no están en la huella; su generador solo perdió la elección de banco (misma secuencia aleatoria).
  - Verificado: build iOS con el reloj; `GamesLanguage` (`all`, `fingerprint`, `spanish-wide`, `spanish-anygram`), `FreeTier`,
    `Trocitos`, `Sudoku`, `Arrows`, `Decoder`, `ReviewPrompt`, `Fleet`. **Sin verificar:** nada en pantalla (no hay cambio visual
    esperado con los juegos en español); una partida guardada antigua con id `en-` (no se abre desde la app desde el 2026-12-20).
  - «Internal TestFlight Build» lanzado con `main` en `0855e47` → build **181** (1.3.3; solo interno, el público no).
- 2026-12-22 (2) — **Sabueso Difícil, con objetos** (mezcla de Sabueso y Elemental; pedido de Josu: «hazla en Difícil y luego
  retiramos Elemental»). **Retirar Elemental: hecho, ver (5)** (toca reparto gratuito por días de
  `FreeTier.freeMystery`, tabla `kuizzy.daily.murdle`, catálogo, textos de tienda y tests de catálogo). No se ha tocado nada de eso.
  - Por qué: medido en 400 casos, en Elemental el culpable y el arma son SIEMPRE los únicos que no salen en las pistas (se resuelve
    leyendo, sin cuadrícula). En Sabueso Medio el asesino es el único sin pista propia en el 82 %.
  - Juego: además de los 5 sospechosos hay 5 objetos (uno por clase: dibujos y palabras distintos) que se colocan o anotan como
    «Quizá» igual que una persona. El objeto es un dato de la CASILLA (se puede poner sin saber quién está). Un objeto puesto
    cuenta como «aquí hay alguien» para fila y columna. Se guardan en `fill` con `o<objeto>` e `i<objeto>-f-c`.
  - Generador en `MurdokuHard.swift` (sin SwiftUI). `MurdokuDeduction` tacha casillas y nunca supone: un caso solo vale si llega al
    final así → solución única y sin tantear. Se quita toda pista que sobra; quedan 7–10. Exige que sin las pistas de
    objetos no se pueda situar a la gente, y que ni el asesino ni su arma se delaten por ser los únicos sin pista.
  - Dónde: solo fuera del diario (de pago, como los demás «otro»): menú + de la portada, «Generar otro», menú … del juego y
    «Siguiente caso» (mismo nivel). **El diario sigue en Medio y no cambia**: `makeScene` se sacó de `generate` sin tocar el orden
    de `rng`; huella idéntica en 1.500 semillas. Ids `murdoku-h-<semilla>`. Tiempos en serie propia (`murdoku-hard`):
    no entran en la media ni el récord del Medio. La media inicial de 20 min es a ojo, sin medir.
  - En Difícil, barra de pistas bajo el tablero (con 10 pistas la lista queda lejos) en vez del texto de ayuda. Descartado: arrastrar
    objetos y una matriz persona/objeto (era lo que hacía farragoso a Elemental).
  - Capturas: `NR_GAME=murdoku NR_MURDOKU_LEVEL=hard` (+ `NR_MURDOKU_DEMO`). Partida automática fuera del repo: `sabueso_ui.sh`.
  - Verificado: build; `Tests/SabuesoHard/run.sh 1200` (fuerza bruta independiente: 1 solución, pistas ciertas, determinista);
    `GamesLanguage` (`all`, `fingerprint`), `FreeTier`, `Sudoku`, `ReviewPrompt`; caso completo con toques en el iPhone 18 Pro (rechazos,
    deshacer, cerrar y reabrir, resolver, siguiente, cambiar a Medio); captura en iPad. **Sin verificar:** si la dificultad
    gusta (nadie ha jugado uno entero pensando), iPhone real, VoiceOver, letra grande y la pantalla exterior del Duo.
- 2026-12-22 (3) — **Sabueso: reparto de 20 personajes** (antes 5 dibujos fijos; pedido de Josu: «más fichas»). Salen 5 por caso, en Medio
  (diario incluido) y Difícil.
  - `MurdokuCast.swift`: cada personaje es SIEMPRE el mismo animal, nombre y oficio. Los 5 dibujos de antes no cambian; los 15
    nuevos están en `MurdokuPortraits.swift`, distintos por silueta (a 13 pt en las notas). Para añadir más: al final de la lista.
  - `MurdokuPuzzle.cast` se elige con azar propio (`MurdokuCharacter.pick`): **plano, pistas y solución de cada semilla no cambian**
    (huella idéntica en 700 semillas de cada nivel); solo nombres y caras, también en una partida ya empezada. La base lunar
    ya no tiene nombres propios (Vega, Orión… son del reparto común). Elemental sigue con sus nombres de tema.
  - **Fallo encontrado de paso (ya estaba antes):** el menú «…» perdía toques porque el segundero rehacía la barra con el menú abierto.
    Medido con toques: reloj normal 1/20 (y 2/28 en otra tanda), reloj a 4 Hz 6/20; con `MurdokuMoreMenu` aparte y `.equatable()`, 0/20 y
    0/20. **Pendiente, sin medir:** otros juegos con reloj y menú en la barra (Sudoku) pueden tener lo mismo.
  - Verificado: build, `SabuesoHard` (con comprobación del reparto), `GamesLanguage` (`all`, `fingerprint`), `FreeTier`, partida completa con
    toques, hoja con los 20 retratos. **Sin verificar:** iPhone real.
- 2026-12-22 (4) — **Sabueso: tres niveles, 24 objetos dibujados y casilla de la víctima.** Josu, tras probar el Difícil: «que esto escale
  hacia abajo, y se quede un único juego… hace falta un modo más fácil», «la víctima se marca con una v pequeña», «dibuja también
  los objetos… candelabro… y que haya más».
  - **Niveles** (`MurdokuPuzzle.Level`): **Fácil** = el de siempre sin objetos (antes «Medio») y sigue siendo el diario, idéntico (huella
    igual en 1.000 semillas); **Medio** (nuevo, ids `murdoku-m-…`) = con objetos pero con pistas que hablan del plano, ~2
    comparaciones y a veces «Félix llevaba el cinturón»; **Difícil** = igual que antes (~8 comparaciones). Medido en 120 casos,
    vueltas de razonamiento hasta cerrar: Fácil 2–4, Medio 3–6, Difícil 3–10. Medio tarda ~0,1 s en generarse (máx. 0,5 s en el Mac).
    Serie de tiempos por nivel (`murdoku-medium`, estimación inicial 14 min, sin medir). `NR_MURDOKU_LEVEL=easy|medium|hard`.
  - **Objetos** (`MurdokuItems.swift` datos, `MurdokuItemArt.swift` dibujos en `Canvas`): 24, cada uno con el suyo (antes un trazo por clase:
    el candelabro era un martillo). `family` evita dos parecidos en un caso; `notIn`, los que no pegan con la ambientación. El margen
    va dentro del lienzo porque `Canvas` recorta. Los casos Difíciles por semilla cambian (otros objetos).
  - **Víctima:** casilla entera rayada, borde coral y silueta (`MurdokuVictimMark`), también en la leyenda y en las reglas.
  - **Segundo «…» en la exterior del Duo real:** era el título del caso, que con la isla abierta no cabía en la columna y el sistema lo
    metía en un menú. Ahora ahí pone «Sabueso» (`columnTitle` de `pzGameTitle`) y el título del caso va en el expediente.
  - Texto viejo mal: «estaba sentado en al sofá» → «estaba justo en el sofá».
  - Verificado: build, `SabuesoHard` (400 de Medio y 400 de Difícil por fuerza bruta), `GamesLanguage`, `FreeTier`, `ReviewPrompt`; partida entera
    con toques en Medio y en Difícil (iPhone 18 Pro); capturas en iPhone y en la exterior del Duo (simulador). **Sin verificar:**
    el segundo «…» en el Duo real (el simulador no tiene isla), si Medio gusta jugándolo, iPad con los dibujos nuevos.
- 2026-12-22 (5) — **Elemental retirado: queda un solo misterio, Sabueso.** Pedido de Josu («que se quede un único juego»). Va en un commit
  aparte para poder revertirlo solo.
  - `.murdle` sale de `PuzzleKind.allCases` (se conserva el `case` para decodificar datos antiguos): catálogo de 11 en español. Fuera
    la vista, el generador, los casos de robo y sus tres imágenes. `MurdleGame.swift` → `MurdokuGame.swift`; las cinco ambientaciones
    son ahora `MurdokuSetting`. Su `shuffles` solo gasta el mismo azar que antes: **el diario no cambia** (huella idéntica en 1.000 semillas).
  - **Lo gratis (decisión mía):** sin otro misterio con el que turnarse, el Sabueso diario (Fácil) es gratis TODOS los días; fuera
    `FreeTier.freeMystery` y el candado de la portada. Medio y Difícil siguen siendo de pago (no son diario). La lista de ventajas de
    la compra dice «Sabueso Medio y Difícil, con objetos».
  - Game Center: 23 tablas en el código. `kuizzy.daily.murdle` NO se ha tocado en App Store Connect: la usa la versión publicada.
  - **Pendiente al preparar la próxima versión de la tienda:** «doce pasatiempos» y las menciones a Elemental o a «dos misterios» en
    `metadata/` y en `docs/PRENSA.md`, y archivar esa tabla.
  - Verificado: build con el reloj embebido; `GamesLanguage` (`all`, `fingerprint`), `SabuesoHard` 400 por nivel, `FreeTier`, `ReviewPrompt`,
    `Sudoku`; partida entera con toques en Medio y Difícil; capturas de la portada sin pagar («0 de 11») y de Sabueso en iPad. **Sin
    verificar:** iPhone, iPad y Duo reales; una racha o partida guardada de Elemental tras actualizar (solo se comprueba que el tipo se decodifica).
- 2026-12-22 (6) — **Sabueso: tocar una pista sombrea dónde se cumple.** Josu leyó «al sur de la mesa» como «en su misma columna»; es cualquier
  fila por debajo. `MurdokuPuzzle.zone(of:placed:)`: casillas donde puede estar quien nombra la pista SOLO por esa pista (sin víctima ni
  muebles que bloquean); las de fuera se oscurecen y el mueble o la estancia siguen recuadrados. No usa las demás pistas ni las ×. Las que
  comparan a dos necesitan a uno (y solo uno) colocado; si no, no se sombrea nada. En los tres niveles. El texto de las pistas no cambia
  (se le ofreció a Josu y pidió solo el mapa).
  - Verificado: `SabuesoHard` compara cada zona con el comprobador independiente (500 de Fácil, 400 de Medio y 400 de Difícil),
    `GamesLanguage`, build, partida entera con toques en Medio y Difícil, capturas. **Sin verificar:** iPhone real, VoiceOver.
- 2026-12-22 (7) — **Sabueso: la regla de la víctima, como última pista; mapa sin ruido.** Josu resolvió un Medio porque «la víctima no podía
  estar sola», pero le cabían dos soluciones. No era un caso roto: medido en 150 por nivel, todos tienen solución única CON la regla «una
  sola persona con la víctima»; sin ella habría varias en el 49 % de los Medio y el 62 % de los Difícil (Fácil, 0 %). Solo se decía en el
  expediente y en las reglas.
  - `Clue.oneWithVictim` = «Con la víctima había una sola persona: el asesino.», siempre la ÚLTIMA en Medio y Difícil (Josu la quiso última,
    no primera). Va detrás de las demás, así que los casos por semilla y las pistas ya marcadas no cambian. **Descartado por Josu:** que
    el generador de Medio haga que no se necesite.
  - Mapa («hay mucho ruido»): fuera las × automáticas de fila y columna (la casilla se apaga; la × es solo la del jugador); fuera el «?» de
    los «quizá» (mini retratos más grandes); las fichas ya no quedan tapadas por el nombre de la estancia (`labelledCells`).
  - Con una pista tocada (`spotlight`) el mapa enseña solo las personas y objetos que nombra; el resto, en sombra. El ojo junto a «5 / 10»
    (o tocar la pista) enseña todo otra vez; también vuelve solo al mover una ficha que la pista no nombra, al borrar y al deshacer.
  - Verificado: `SabuesoHard` 400 por nivel, `GamesLanguage` (`all`, `fingerprint`), `FreeTier`, huella del Fácil idéntica, partidas con toques en
    Medio y Difícil (con el ojo y la última pista), capturas en iPhone e iPad. **Sin verificar:** iPhone real, exterior del Duo, VoiceOver.
- 2026-12-22 (8) — **Sabueso Medio: fuera la pista de una en una sobre los controles; mapa más grande.** Pedido por Josu («en Medio, quita
  la pista de arriba, y haz más grande el mapa»). `hasStepper` = solo Difícil; `controlsReserveItems` = 290 (antes 368).
  - Lado del mapa: iPhone 18 Pro 310 → 370 pt (todo el ancho), exterior del Duo +31 %. «Comprobar el caso» sigue a la vista sin desplazar.
    En iPad no cambia: allí manda el ancho de la columna.
  - Las pistas de Medio, en la lista de debajo (tocar una filtra el mapa igual, pero hay que volver a subir para verlo, como en Fácil). La
    ayuda del toque pasa debajo del botón. Difícil sigue igual.
  - Verificado: partidas con toques en Medio y Difícil, `GamesLanguage`, `FreeTier`, capturas en iPhone, exterior del Duo e iPad (simulador).
    **Sin verificar:** iPhone y Duo reales, VoiceOver.
- 2026-12-22 (9) — **Sabueso Difícil: también sin pase de pistas y con el mapa grande.** Pedido por Josu. Borrados `clueStepper`, `clueStep` y
  el ojo: Medio y Difícil comparten pantalla y medidas. El mapa entero vuelve tocando la pista otra vez en la lista, o solo al mover
  una ficha que no nombra, borrar o deshacer. Verificado: partidas con toques en los dos niveles, `GamesLanguage`, `FreeTier`, capturas en
  iPhone y exterior del Duo (simulador). **Sin verificar:** iPhone y Duo reales, VoiceOver.
- 2026-12-22 (10) — **Joystick opcional en los tres arcades del iPhone; Marcianitos con el fondo hasta los bordes.** Pedidos por Josu.
  - `ArcadeStick.swift`: joystick en pantalla que fija velocidad. FLOTANTE: la base va donde se apoya el pulgar y lo sigue si se sale; en
    reposo, abajo al centro (vertical) o en la esquina izquierda (ventana más ancha que alta). Se elige con «Dedo | Joystick» en el
    inicio y en la pausa; una sola preferencia (`arcade.stick`), apagada por defecto. Con él, en vertical el juego deja libre una franja
    abajo (`reserve`). Escuadrón gana un botón de tonel. Velocidades en el `follow` de cada juego. **No hecho:** mandos físicos.
  - Marcianitos: `AlienWorld.drawBackground` separado; el iPhone lo pinta a tamaño de ventana y sin recorte. `sideMargin`: los marcianos
    entran y los disparos salen por el borde de la ventana, no por el del campo. El campo (máx. 340 lógicos) y la dificultad no cambian.
  - Verificado (simulador, con toques: `../arcade_ui.sh testAliens testPlanes testLeaks testApaisado`): elegir, moverse a los dos lados, tonel,
    pausa y volver al dedo en iPhone vertical; tumbado e iPad girado. Tests `Aliens`, `Leaks`, `Squadron` (falló 1 de 2, la intermitente de
    «montaña»). **Sin verificar:** Duo real (la interior simulada sale en negro hoy), si las velocidades se sienten bien, y pulsar el tonel
    CON el pulgar en el joystick (dos dedos).
- 2026-12-22 (11) — **Sabueso diario = Medio, con objetos.** Pedido por Josu («el de los objetos pasa a ser el por defecto; el fácil, déjalo como
  modo fácil»). `MurdokuPuzzle.Level.daily`; id del diario `murdoku-m-<semilla>`. Es también lo que sale en «Renovar todos» si no se ha
  elegido otro nivel. **Gratis: solo el Medio de cada día**; Fácil y Difícil, sueltos y de pago (así estaba lo que no es diario).
  - Récord de la portada: serie `murdoku-medium` (`PuzzleKind.dailySample`). La serie vieja `murdoku` son tiempos de Fácil y ahí se queda.
  - El día de actualizar, un Sabueso ya hecho sale otra vez pendiente (es otro caso).
  - **Pendiente de decidir por Josu antes de la próxima versión de la tienda:** la tabla `kuizzy.daily.murdoku` mezclaría los tiempos de Fácil de
    quien siga en 1.3.2 con los de Medio. Solución limpia: tabla nueva y archivar la vieja (hay que crearla en App Store Connect).
  - Verificado: build; `GamesLanguage` (`all`, con el id y el récord del diario; `fingerprint`), `SabuesoHard` 400 por nivel, `FreeTier`; en el simulador, el diario sin
    pagar y partidas enteras con toques en Medio y Difícil. **Sin verificar:** iPhone real y cuánto se tarda de verdad en un Medio (14 min es a ojo).
- 2026-12-22 (12) — **Eco en el reloj; Flechazo y Laberinto pasan a Arcade; Sopa más pequeña.** Pedidos por Josu.
  - **Eco** (EN Echo; `WatchEchoView.swift`, `WatchArcade.echo`): repetir la secuencia de colores. Cuatro teclas con color, símbolo, nota
    (sintetizada, sesión `.ambient`) y háptica propios; crece de una en una y acelera; un fallo u 8 s sin tocar acaban la partida.
    Puntuación = rondas. Nombre propio porque «Simon» es marca. Motor `EchoWorld` sin WatchKit: `Tests/Echo/run.py`.
  - **Flechazo y Laberinto** (`PuzzleKind.isArcade`): tarjetas en la sección Arcade del iPhone y del reloj. Fuera del contador del día, la racha y
    «Siguiente»: el día son 9. Siguen la regla de los arcades (uno gratis al día, rotando entre 5 en iPhone y 12 en reloj; el resto con Kuizzy
    completo). **Esto último es decisión mía:** antes sus diarios eran gratis todos los días. La primera partida del día sigue siendo la de la
    semilla del día, así que sus tablas diarias de Game Center valen.
  - **Sopa:** 10×10 con 8 palabras de 4 a 8 letras (antes 14×14 con 10), solo →, ↓ y ↘, nunca del revés ni una dentro de otra. La de hoy ya
    guardada, si no se ha empezado, se cambia por la nueva. **Fallo visto en captura y corregido:** sorteando entre los huecos libres salían las
    ocho en horizontal (la primera cerraba el paso a las verticales). Ahora se elige la dirección menos usada; en 40 semillas, máximo 4 en una.
  - Verificado: builds; `Echo`, `FreeTier`, `Arrows`, `TiltMaze`, `Leaks`, `Aliens`, `Squadron`, `Jump`, `Drift`, `GamesLanguage` (3 modos); en simulador
    con toques, una Sopa entera, la portada y el modo sin pagar; capturas de Eco en 42 y 49 mm. **Sin verificar:** reloj real (si las cuatro
    hápticas se distinguen, si el sonido se pisa con el de las hápticas del sistema, ritmo y dificultad), iPhone real, VoiceOver.
  - **Pendiente de decidir por Josu:** Eco no tiene tabla en Game Center (no se envía); la diaria de la Sopa mezclaría tiempos de 14×14 y 10×10
    con quien siga en 1.3.2, igual que la de Sabueso. **Para la ficha de la tienda:** ya son 9 diarios, y Flechazo y Laberinto son arcades.
- 2026-12-23 — **Sabueso: «junto a» dice la estancia, y fuera las pistas que se pisan.** Josu pidió mirar las pistas del diario de hoy («El último
  aplauso»): dos señalaban la misma casilla única, otras dos eran una sola partida («Nora llevaba la sartén» + «quien llevaba la sartén estaba
  junto a la mesa») y cuatro de ocho eran «junto a». Además «junto a» solo vale dentro de la estancia del mueble y eso solo estaba en las
  reglas: sin saberlo, 29 de 100 casos tienen varias soluciones.
  - Texto en los tres niveles: «Lucía estaba en la estancia Tramoya, junto a la lámpara.» (`besidePhrase`).
  - Medio y Difícil: `MurdokuPuzzle.repetitions` cuenta como defecto dos pistas a la misma casilla única, más de dos «junto a» y un «llevaba» cuando
    otra pista ya deja a esa persona u objeto en una o dos casillas. Intentos 80 → 240 (con 80 se colaba un 5 %; con 240, 0 de 400).
  - Solo para semillas posteriores al diario del 2026-12-23 (`lastLooseSeed`): el de hoy no cambia. Los casos sueltos usan semillas de 64 bits
    y salen ya con lo nuevo. Generar un Medio: 0,2 s de media y 2 s el peor (Mac).
  - Verificado: `SabuesoHard` 400 por nivel (con la comprobación nueva y el diario del 23 fijado), `GamesLanguage` (`all`, `fingerprint`), `FreeTier`,
    en el simulador el diario y partidas enteras de Medio y Difícil. **Sin verificar:** iPhone real (el peor caso de generación tardará más).
- 2026-12-23 (2) — **Tablas nuevas de Game Center, Eco en el iPhone y joystick rehecho.** Pedidos por Josu («es muy difícil de usar»).
  - **Tablas creadas por API** (ES/EN, versión 1 en `PREPARE_FOR_SUBMISSION`): `kuizzy.arcade.echo` (`51ae09ea-d691-4be9-bcaa-e77a4da84253`, versión
    `136d30d2-fb16-4ba2-adbb-0bb3c2f18331`; una sola para reloj e iPhone: mismo motor y reglas), `kuizzy.daily.murdoku.medium`
    (`742eca22-91b0-4936-937b-c37732d7637b`, versión `c8bf9341-bbff-4cd4-af2e-cd08602f48c3`) y `kuizzy.daily.wordsearch.10.es`
    (`4f5b4ec9-29e2-493d-8e72-412987621a01`, versión `b2f4cf3f-0974-42c2-9b5b-4ff5b797b05d`), diarias a las 23:00 UTC. El código ya envía ahí: 24 ids.
  - **PENDIENTE en la próxima versión de la tienda:** meter esas 3 `gameCenterLeaderboardVersions` en el envío y, cuando esté publicada, archivar
    `kuizzy.daily.murdoku`, `kuizzy.daily.wordsearch.es` y `kuizzy.daily.murdle` (ahora NO: las usa la 1.3.2).
  - **Eco en el iPhone:** `EchoGame.swift` con `EchoWorld` (`frame` = sitio del tablero). Los arcades del iPhone son 6 y el gratis rota entre 6.
    Récord `arcade.echo.best`. `EchoSound` compartido; en iPhone, un solo tipo de toque háptico.
  - **Joystick:** a fondo con 32 pt de pulgar (antes 50); velocidades −20 a −30 %; `horizontal` en Marcianitos y Goteras (antes, bajar el pulgar
    quitaba fuerza lateral: con `hypot` de los dos ejes); tocar un lado del dibujo empuja ya hacia allí; en Escuadrón, con joystick el tonel va solo
    en el botón (los golpecitos para afinar lo disparaban). **Descartado con simulación** (jugador con 0,2 s de reacción): sumar el
    movimiento directo del pulgar a la velocidad (peor en todos los casos) y arrancar despacio y acelerar (muy malo en Goteras).
  - Verificado: `Stick` (nuevo), `Echo`, `Aliens`, `Leaks`, `Squadron`, `FreeTier`, `GamesLanguage` (`all`, `fingerprint`); en el simulador, con toques
    (`../arcade2_ui.sh Clase/test`): 4 rondas de Eco, fallo, pausa y repetir; joystick en los tres, vertical y tumbado; portada con y sin pagar.
    **Sin verificar:** iPhone real (tacto del joystick, sonido y háptica de Eco), Eco en iPad y Duo, VoiceOver, envíos con cuenta real.
- 2026-12-23 (3) — **Joystick de Escuadrón: «se me va para arriba» (Josu, build 202).** De lado iba bien; no se tocan Marcianitos ni Goteras.
  - Causa: el pulgar barre inclinado y el avión descansa en el borde de abajo: lo que se cuela hacia abajo se pierde y lo de arriba se acumula. Además,
    apoyar el pulgar por encima del centro del dibujo ya empujaba hacia delante.
  - `ArcadeStick` en dos ejes: hasta 28° sobre la horizontal es solo de lado (dirección tal cual desde 48°); zona muerta vertical propia (8 a 18 pt);
    la altura del centro sigue al pulgar al barrer casi plano (NO en diagonal: la primera versión lo hacía siempre y anulaba las diagonales
    a propósito; lo enseñó una captura, no la prueba); al apoyar, la altura del centro es siempre la del pulgar.
  - Velocidad vertical 210 → 170 y, de punta a punta, 0,95 s como poco: en la exterior del Duo el campo es de 206×300 lógicos (iPhone 18 Pro, 200×435)
    y con joystick el recorrido vertical es la mitad (≈79 frente a 165, con márgenes seguros aproximados): se cruzaba en 0,4 s.
  - `Tests/Stick`: vaivén de ±45 pt a 25°, antes subía 50 pt y ahora 1.
  - **Control «Inclinar»** (pedido por Josu) en Escuadrón, Marcianitos y Goteras: `ArcadeTilt.swift`, con el sensor de la Bola (`TiltInput.angles()`).
    Inclinación = POSICIÓN, no velocidad (nada se acumula): 18° a cada lado; en Escuadrón, 18° hacia delante arriba y 6° hacia atrás abajo. El centro es
    la postura al empezar, al seguir tras la pausa o al cambiar la ventana. Un toque = tonel. La pantalla no se apaga. Preferencia nueva `arcade.control`
    (dedo/joystick/inclinar); hereda la antigua `arcade.stick`. Depuración: `QW_TILT="derecha,haciaTi"` en grados.
  - Preguntado por Josu y NO cambiado: en la exterior del Duo se ve un 30 % menos de campo por delante en Escuadrón. Alejar la cámara ahí es el `300` de `SquadronField`.
  - Verificado: `Stick` (35), `TiltMaze`, `Squadron`, `Aliens`, `Leaks`, `GamesLanguage`; `ArcadeStickUITests` (5) con capturas; tras el ajuste vertical, `testPlanes`,
    `testInclinar` y `testApaisado`. **Sin verificar:** sensor real (signos y sensibilidad), pulgar de verdad, Duo, iPad, si inclinar gira la pantalla.
- 2026-12-23 (4) — **Escuadrón: cámara más lejos en la exterior del Duo, y solo ahí** (Josu). `SquadronField`: alto lógico mínimo 360 en vez de 300 si la ventana mide
  menos de 500 pt de ancho y su proporción está entre 1 y 1,6. Pasa de 206×300 a 247×360 (un 20 % más por delante; ampliación 2,26 → 1,88). El iPhone normal, el
  interior del Duo y el iPad no cambian. El interior del Duo en vertical (669×951) también ve 300: no tocado.
  - Verificado: `Squadron` y `testPlanes` en un simulador del Duo (exterior, borrado después), con capturas. **Sin verificar:** Duo real.
- 2026-12-23 (5) — **Fuera el joystick: «Deslizar».** Josu, tercera queja: «espero que pare, pero la nave sigue yendo», y pidió buscar repos públicos.
  - Los joysticks públicos (MarcoFazioRandom/Virtual-Joystick-Godot, nipplejs) hacen lo mismo que hacía el nuestro: base flotante que sigue al pulgar y
    VELOCIDAD, así que para frenar hay que volver al centro. En los foros de naves (shmups.system11.org) lo que se recomienda en móvil es el arrastre relativo.
    **No volver a afinar un joystick de velocidad:** tres intentos (entradas 2, 3 y 4 de hoy) no lo arreglaron. Está en el historial (`b639806`).
  - `ArcadeSlide.swift` (sustituye a `ArcadeStick.swift`): la nave copia el movimiento del pulgar, apoyado donde sea; ×1,6 a ×2,4 según el ancho, 25 % menos en
    vertical; pulgar quieto = nave quieta en ese fotograma. El valor guardado sigue siendo `"stick"`: quien usaba joystick pasa a «Deslizar».
  - Sin joystick dibujado no hay franja reservada: el avión y la nave vuelan más abajo (Escuadrón 142 → 34 pt sobre la zona segura; Marcianitos 142 → 48, y con
    Dedo 110 → 80). Fuera también el botón de tonel: un toque corto, como con el dedo. Textos de «Dedo»: «… sigue a tu dedo».
  - Marcianitos en la exterior del Duo: los corazones tapaban «Oleada N».
  - Verificado: `Slide` (16; antes `Stick`), `Squadron`, `Aliens`, `Leaks`, `GamesLanguage fingerprint`; `ArcadeStickUITests` (5) en iPhone y `testPlanes` + `testAliens`
    en un simulador del Duo (borrado), con capturas. **Sin verificar:** pulgar de verdad, iPad.
- 2026-12-24 — **Marcianitos (iPhone): la dificultad ya no sube de golpe.** Josu: «¿puede pasarle como a Escuadrón?». Sí: medido con el piloto (200 partidas por
  oleada, solo sirve para comparar), los golpes/min pasaban de 1,4 a 4,1 en la 2.ª oleada (se estrenaban a la vez bombas en picado, tiradores y blindados)
  y a 7,0 en la 4.ª.
  - Una novedad por oleada: 2 blindados y bombas en picado (la mitad de los picados), 3 tiradores, 4 escuadrillas, 5 nodriza, 6 blindados de 3. Velocidades y
    frecuencias, al 60 % del ritmo (`pace`). Primera nodriza: casco 60 (antes 85) y dispara un 35 % más despacio (`motherEase`); la 2.ª no cambia.
  - Ahora: 1,5 · 2,7 · 2,8 · 4,1 · nodriza · 5,4 · 7,3 · 6,3 · 7,7. La primera nodriza, de 78 a 52 s y de 4,8 a 3,4 golpes. **El reloj no cambia** (todo va con `extras`).
  - Misma tabla de Game Center: los récords nuevos salen algo más fáciles (Josu avisado).
  - Verificado: `Aliens` (16, con la curva fijada), `Squadron`, `Leaks`, `Slide`, `Echo`, `FreeTier`, `GamesLanguage`, build. **Sin verificar:** si jugando se nota bien.
- 2026-12-24 (2) — **Versión 1.3.3 ENVIADA a revisión** (08:37 UTC, envío `d1da3d59-4523-4c57-9927-23ab06c90d60`, `WAITING_FOR_REVIEW`; pedido de Josu). Versión
  `6c603c20-6256-4550-8fc7-17bfc5295083`, publicación automática, **build 209** («External TestFlight Build», `c412403`; no añadido a «Público»). Etiqueta **`v1.3.3`**.
  Lleva las 3 tablas nuevas (Eco, Sabueso Medio, Sopa 10×10). `asc validate`: 0 errores, 0 avisos.
  - **PENDIENTE cuando esté publicada:** archivar `kuizzy.daily.murdoku`, `kuizzy.daily.wordsearch.es` y `kuizzy.daily.murdle`.
  - Textos en `metadata/version/1.3.3/`: nueve pasatiempos, sección Arcade, fuera Elemental, lo gratis y lo de pago al día. Notas de revisión al día. `docs/PRENSA.md` igual.
  - Capturas: rehechas portada y Sabueso (iPhone e iPad, es-ES y en-US); el resto se conserva. El `.app` Debug normal tarda más que las esperas de `Tools/ficha` en generar
    los diarios y salía la portada en todas: compilar con `SWIFT_OPTIMIZATION_LEVEL=-O`.
  - **Pendiente, fuera de este repo:** la web (`app-sites/kuizzy`, `index.html` y `prensa.html`) puede seguir hablando de doce pasatiempos o de Elemental. La captura de la portada del
    reloj (es-ES) enseña aún Laberinto entre los pasatiempos.
  - **Sin verificar:** la ficha vista en la tienda; envíos a las tablas nuevas con cuenta real; sensor de «Inclinar» en un iPhone real.
- 2026-12-24 (3) — **1.3.3 aprobada y YA EN LA TIENDA** (salió sola, 09:58 UTC); las 3 tablas nuevas, `LIVE`. **Sin archivar aún** las tres viejas (`murdoku`, `wordsearch.es`, `murdle`): quien
  siga en 1.3.2 envía ahí; preguntado a Josu cuándo. Web (`app-sites/kuizzy`) actualizada en disco (textos, capturas, `og.jpg`, ZIP de prensa); despliegue pendiente de `wrangler login`.
- 2026-12-25 — **Sabueso Medio: menos pistas abstractas; versión 1.3.4.** Josu, por el diario de hoy: «las pistas son algo abstractas». Cierto y no solo hoy: 4 de sus 8 pistas
  no señalaban casi nada y ninguna dejaba a alguien en una o dos casillas. Medido en 200 diarios: 3 o más vagas en el 68 %, objeto contra objeto en el 51 %, sin arranque en el 22 %.
  - Vaga = compara a dos, o deja 9 casillas o más (`vagueness`). Medio: como mucho dos, ninguna de objeto contra objeto y al menos una pista que deje una o dos casillas.
  - Se limita al REPARTIR las pistas (`candidate`), no solo descartando casos: así genera en ~45 ms de media y 0,24 s el peor (Mac; antes 137 ms y 0,9 s). **Descartado:** solo
    contarlo como defecto (0,7 s de media y volvían las repetidas en un 6 %).
  - Desde el diario del 26 (`lastVagueSeed`); hasta el del 25, idénticos. Fácil y Difícil no cambian. El Medio sale algo más fácil. Con 1.3.3 y 1.3.4 a la vez, el
    diario es distinto en cada versión y comparten tabla (`kuizzy.daily.murdoku.medium`); Josu avisado.
  - Verificado: `SabuesoHard` 400 por nivel (fuerza bruta) y todos los diarios hasta fin de 2028; `GamesLanguage` (`all`, `fingerprint`), `FreeTier`, build. **Sin verificar:** si jugando se
    nota mejor, tiempo de generación en iPhone real; no se ha abierto en el simulador (no cambia la interfaz).
- 2026-12-26 — **Sopa en tres tamaños, tabla en Sabueso, fuegos artificiales nuevos y una tarjeta que no abría.** Los tres primeros, pedidos por Josu.
  - **Sopa** (`WordSearchSize`): 8×8 con 6 palabras, 10×10 con 8, 12×12 con 10. El diario alterna (`dayIndex % 3`; hoy, grande). Al pedir otra se elige: «+» y pulsación larga
    de la portada, «…» de la partida y «Jugar otra sopa» del resultado. La mediana por semilla no cambia. Tiempos y récord por tamaño (la mediana sigue en `wordsearch`); el récord de
    la portada es el del tamaño de hoy. Una de hoy ya guardada con otro tamaño y sin empezar se cambia. **Tabla de Game Center:** la misma (`daily.wordsearch.10.es`, se vacía
    cada día); hasta que todos actualicen, quien siga en 1.3.3 compite ahí con 10×10 todos los días. Josu avisado.
  - **Sabueso, «Quién llevaba qué»** (`MurdokuTable.swift`, bajo las pistas, Medio y Difícil). Josu: lo abstracto era que «se ha perdido la tabla persona objeto» (la de Elemental; aquí se había
    descartado el 22). Toque: × → ✓ → vacío. Lo que dice el mapa o un ✓ de la misma fila o columna sale solo y tenue; las contradicciones, en coral. No cuenta para resolver. Se guarda
    en `fill` (`t<persona>-<objeto>`) y entra en Deshacer. `Grid` la hacía más ancha que la pantalla: filas con `HStack`.
  - **Fuegos** (`PZFireworks.swift` y `.metal`; antes dentro de `PZResultSheet`): estelas continuas (textura que se apaga), resplandor, colores vivos del tono del juego (antes el tono apagado de la
    tarjeta), seis explosiones, guion con traca final y pantalla oscurecida detrás (`night`; menos en «Caso cerrado», que tapaba quién fue). Se apagan al cerrar el resultado. `NR_FUEGOS=<juego>` los lanza solos.
    Josu, tras probar el build 214: «un poco larga». De 6,4 s a 4: ocho cohetes en vez de doce, más seguidos, y el sauce final cae antes. Visto en vídeo en un simulador de iPhone.
  - **Fallo que ya estaba (también en 1.3.3):** tras pedir otra partida DESDE DENTRO de un juego y volver, su tarjeta de la portada no abría: `route` cambia con la pantalla abierta y SwiftUI no lo
    vacía al volver. `show(_:)`. Afectaba a todos los que piden otra desde dentro.
  - Un `Menu` no dibuja la pastilla de los botones de resultado (sale un cuadro amarillo): `confirmationDialog`.
  - Verificado: `GamesLanguage` (`all`, `spanish-wide` con 730 diarios y 60 semillas por tamaño, `fingerprint` idéntica), `SabuesoHard`, `FreeTier`, `ReviewPrompt`, `Arrows`, `Fleet`, `Sudoku`; con toques en un simulador
    temporal: Sopa resuelta y los menús, venta sin pagar, tabla, partida entera de Sabueso Medio, tarjetas; vídeo de los fuegos en iPhone y iPad. **Sin verificar:** fluidez de los fuegos en un iPhone
    real, exterior del Duo, VoiceOver en la tabla.
- 2026-12-27 — **Crucigrama: las palabras se repetían mucho, y «Generar otro» daba el mismo.** Josu: «Ara, ebrio, eco, pacto, era, aérea…». Medido en 180 diarios: el 49 % de las palabras
  de cada uno había salido en los 7 días anteriores (ARO, cada 2,7 días). Tres causas:
  - **Formas:** unos 13 huecos de 3 letras al día para un banco de 118. Ocho formas 9×9 nuevas (`bigShapes`), 24–28 palabras de 3 a 7 letras y solo 2–6 huecos de 3. **Descartado:** cruce > 75 %, no se llenan.
  - **Sin memoria entre días:** ahora ninguna palabra (ni su plural, `family`) vuelve en 8 días (`restDays`). El diario sigue dependiendo solo de la fecha (Game Center): bloques de 8 días, los
    pares miran su bloque y los impares también los dos vecinos (`neighbours`). Descartado guardar lo visto en cada aparato: daría diarios distintos.
  - **Banco:** 568 palabras de 3–5 letras con definición a mano (`Tools/lexicon/clue_additions_2.py`): 1.601 → 2.169.
  - Resultado, 365 diarios: ninguna antes de 9 días; la más repetida (OTAN), 28 veces al año. Hasta 0,13 s por diario (Mac, -O); la búsqueda va ahora con bytes.
  - **Bug que ya estaba:** `make(.minicross)` sin `dayIndex` devolvía el diario de HOY. Ahora usa la semilla y evita los 8 últimos creados en el aparato (`recentCrosswordWords`).
  - El diario ya guardado hoy no cambia. Quien siga en una versión anterior tiene otro crucigrama y comparte tabla de Game Center. **Cambiar el banco o las formas cambia los diarios futuros.**
  - Verificado: `GamesLanguage` (`all`, `fingerprint`, `spanish-wide` con 400 diarios sin repetir), `FreeTier`, build; en el simulador, el diario y dos «Generar otro» distintos
    (`rotador/UITests/CrucigramaUITests`, fuera del repo). **Sin verificar:** tiempo de generación en un iPhone real; si gustan las definiciones nuevas.
- 2026-12-27 (2) — **El progreso se sincroniza entre iPhone y iPad por iCloud.** Josu: «si abro la app con otro dispositivo, puedo empezar los juegos desde 0. No mola». Todo vivía en
  `UserDefaults`. Almacén clave-valor de iCloud (`NSUbiquitousKeyValueStore`): sin registro ni servidor. **Descartado:** CloudKit (de más para ~16 KB al día).
  - `CloudSync.swift` (`CloudMerger`, sin UIKit, probado con dos aparatos simulados) y `CloudSyncService.swift` (cuándo). Viajan los diarios de hoy CON su tablero (dos versiones de la app
    pueden generar otro con el mismo id), Decoder Infinito, racha, tiempos y récords arcade. No viajan: partidas extra a medias, ajustes, ni nada del reloj (sus diarios son otros).
  - Fusión sin relojes: vector de versiones por aparato. Si lo de la nube desciende de lo último visto, manda (también al borrar una letra o empezar de nuevo); si jugaron por separado, gana la más
    avanzada (terminada > casillas > tiempo). Un diario terminado en un aparato sale hecho en el otro y no vuelve a contar tiempo ni a enviarse a Game Center.
  - Si cambia la partida que está abierta, se rehace la pantalla (`cloudRevision`). Con Decoder abierto no se toca el Infinito: lo reescribe al cerrarse.
  - «Borrar progreso» borra también en iCloud y en los demás aparatos ya sincronizados (marca `wipe`); el texto de Ajustes lo dice.
  - Permiso `ICLOUD` añadido por API al identificador `com.maromeapps.quizzies` (solo el del iPhone).
  - **Un juego nuevo** que guarde fuera de `entry` (`found`/`fill`) tiene que añadirse a `localDaily`/`write`, como Decoder. Gancho DEBUG `NR_CLOUD_TEST=1` (con `NR_GAME=wordle`): «otro aparato» a los 25 s.
  - Verificado: `GamesLanguage` (`all`, `cloud`, `spanish-wide`, `fingerprint`), `FreeTier`, build; en el simulador, Palabro abierto que recibe dos intentos de fuera.
    **Sin verificar:** iCloud de verdad entre dos aparatos reales (el simulador no tiene cuenta) y cuánto tarda en llegar.
  - **PENDIENTE con la versión pública:** la web (`app-sites/kuizzy`, `privacy.html`, `index.html` y sus versiones en inglés) dice que las partidas se quedan solo en el dispositivo; deja de ser cierto.
- 2026-12-28 — **Game Center: sufijo «en <juego>» en las 27 tablas activas, para que el aviso «un amigo te ha superado» diga el juego.** Josu: la notificación da el tiempo pero no el juego.
  El texto lo pone Apple y no se ha encontrado forma documentada de cambiarlo; los nombres de las 27 tablas activas están bien. Truco: el sufijo de la puntuación.
  - Se empezó solo por `kuizzy.daily.anygram.es` (`4808219f-bac1-4b69-a80f-625ae7fa2467`): sufijo singular y plural «en Anygram» (es-ES, `7466813b-9b2f-4233-967a-4373d7802e6a`) e
    «in Anygram» (en-US, `8f0fff6a-2699-4c95-89e6-1c2012e73397`), con `asc game-center leaderboards localizations update --id … --formatter-suffix … --formatter-suffix-singular …`.
    La API lo acepta sobre la versión `LIVE`, sin crear versión de tabla ni enviar nada. Antes no tenía sufijo. Sin cambios de código.
  - **Descartado:** notificación propia (pide servidor y la de Apple llegaría igual).
  - **Quitado y vuelto a poner el mismo día:** el sufijo sí se ve en la clasificación (Josu lo vio) y queda como una ñapa, repetido en cada fila. Aun así Josu lo prefiere a que el aviso no diga el juego: PUESTO, y después en todas las demás a petición suya.
    `asc` no sabe vaciar un sufijo (`""` da error): `PATCH /v1/gameCenterLeaderboardLocalizations/{id}` con `formatterSuffix` y `formatterSuffixSingular` a `null`.
  - **Máximo 15 caracteres** (la API rechaza más): por eso «en Sopa», «en Crucigrama», «en Sabueso» (también el Medio), y reloj e iPhone comparten texto en Escuadrón,
    Goteras y Marcianitos. Flechazo pierde «niveles» y Flotilla «disparos» en español (en inglés queda «shots in Fleet»). Para restaurar: Flechazo `niveles`/`nivel`,
    `levels`/`level`; Flotilla `disparos`/`disparo`, `shots`/`shot`; las demás no tenían sufijo.
  - **Una tabla nueva** tiene que llevar también su sufijo.
  - Verificado: releídos por API los 54 textos (27 tablas × 2 idiomas). **Sin verificar:** que el sufijo salga en la notificación (hace falta que un amigo supere un tiempo).
    **PENDIENTE:** si no sale, quitarlo de todas.
- 2026-12-28 (2) — **Versión 1.3.4 ENVIADA a revisión** (15:42 UTC, envío `0f38728f-5ceb-478b-8b17-69032ba63582`, `WAITING_FOR_REVIEW`; pedido de Josu, que confirma que **iCloud funciona**).
  Versión `09bc427f-ba09-4770-8b17-249ab09835b8`, publicación automática, **build 223** («External TestFlight Build», `f8d1422`; mismo código que el 219, que es `INTERNAL_ONLY` y no vale para
  la tienda; no añadido a «Público»). Etiqueta **`v1.3.4`**. Sin tablas nuevas. `asc validate`: 0 errores, 0 avisos.
  - Textos en `metadata/version/1.3.4/` (novedades, Sopa en tres tamaños, privacidad con iCloud). Notas de revisión con la sincronización. Capturas heredadas de la 1.3.3, sin rehacer.
  - **PENDIENTE, urgente antes de que se publique:** desplegar la web (`app-sites/kuizzy`, corregida en disco: iCloud y Game Center en `privacy.html` y `en/privacy.html`, frase de `index.html`;
    incluye lo atrasado de la 1.3.3). Falta `wrangler login`, que tiene que aceptar Josu en el navegador; el intento de hoy caducó. Proyecto de Pages: `kuizzy-web`.
  - `asc submit preflight` ya no existe: `asc validate`.
- 2026-12-29 — **Crucigrama: ERE ya no es «Nombre de la letra r».** Josu: «¿no sería erre?». Sí: la RAE solo da «erre». Pista nueva: «Siglas de un despido colectivo».
  Cambia la pista, no la palabra: el banco es el mismo y los diarios no cambian (misma tabla de Game Center). **Descartado:** cambiar ERE por ERRE, que sí los cambiaría.
  - Un crucigrama ya guardado puede conservar la pista vieja.
  - Verificado: `GamesLanguage` (`all`, `fingerprint`, `spanish-wide`), `FreeTier`, build. **Sin verificar:** visto en pantalla.
  - Versión **1.3.5** (`project.yml` y `.pbxproj`): la 1.3.4 ya está publicada y su tren, cerrado.
  - «Internal TestFlight Build» lanzado con `main` en `8a9bf5a` → build **226** (1.3.5; solo interno).
- 2026-12-29 (2) — **Web publicada** (`kuizzy-web`, despliegue `aa66278b`): iCloud y Game Center en privacidad y lo atrasado de la 1.3.3. Cierra los pendientes de web del 2026-12-27 (2) y 2026-12-28 (2).
  Verificado: las 8 páginas ES/EN dan 200 y son idénticas a las del disco. **Sin verificar:** vista en navegador.
