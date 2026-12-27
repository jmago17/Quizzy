"""Palabras de 3 a 5 letras añadidas a mano al crucigrama (2026-12-27), para que se repitan menos.
Uso: python3 Tools/lexicon/clue_additions_2.py   (desde la raíz del repo; se puede repetir)
Añade a natural_clues.json solo las que faltan. Sin femeninos ni plurales de palabras que ya están."""
import json, re, unicodedata
from pathlib import Path

ADD = """
ACA|Aquí, en América
AHI|En ese lugar
ODA|Poema de alabanza
NON|Impar
PRO|A favor; lo opuesto a contra
SON|Música tradicional cubana
SOR|Tratamiento de una monja
TIC|Gesto nervioso que se repite
TAC|Prueba médica con rayos X
TOP|Prenda corta sin mangas
YIN|Compañero del yang
BIT|Unidad mínima de información
UNE|Junta dos cosas
LEO|Signo del zodiaco tras Cáncer
RIE|Se carcajea
CAE|Va a parar al suelo
OYE|Percibe un ruido
HAY|Existe
CHE|Muletilla de los argentinos
CID|El Campeador
RAE|Academia que hace el diccionario
UNI|Facultad, para los estudiantes
ADN|Molécula de la herencia
DNI|Documento de identidad español
IVA|Impuesto de cada compra
SPA|Centro con baños y masajes
KIT|Conjunto de piezas para montar
POP|Música de los Beatles
RAP|Música de rimas habladas
PUB|Bar de estilo inglés
WEB|Página de internet
LED|Luz de bajo consumo
WOK|Sartén china honda
GPS|Te guía cuando conduces
AJI|Pimiento picante americano
BIS|Repetición al final del concierto
BOX|Zona de mecánicos en la Fórmula 1
EON|Periodo larguísimo de tiempo
PUF|Asiento blando sin respaldo
PUA|Pincho del erizo
RIN|Río que pasa por Colonia
TOC|Golpe en la puerta
UCI|Sala de hospital para los más graves
ZAS|Ruido de un golpe repentino
DOY|Entrego
VOY|Acudo
MUY|En alto grado
EVA|Compañera de Adán
NOE|Construyó el arca
JOB|Santo de la paciencia
POE|Autor de «El cuervo»
ANA|Nombre que se lee igual al revés
PIB|Lo que produce un país en un año
ONG|Entidad de ayuda sin ánimo de lucro
ONU|Reúne a casi todos los países
ITV|Revisión obligatoria del coche
NBA|Liga de baloncesto estadounidense
DVD|Disco para ver películas
ABAD|Superior de un monasterio
ACNE|Granos de la adolescencia
ACTA|Resumen escrito de una reunión
ADAN|Primer hombre de la Biblia
ALFA|Primera letra griega
ALLI|En aquel lugar
AMEN|Final de una oración
ANTE|Piel suave; en presencia de
AQUI|En este lugar
ARCE|Árbol de la bandera de Canadá
ASAR|Cocinar en el horno
ASCO|Repugnancia
ASEO|Limpieza; cuarto de baño
ASIA|Continente más grande
ASMA|Enfermedad que dificulta respirar
ASTA|Cuerno; palo de la bandera
ATAR|Sujetar con cuerda
ATEO|No cree en ningún dios
AUGE|Momento de mayor éxito
AURA|Halo que rodea a una persona
AYER|El día antes de hoy
AZAR|Casualidad
BATA|Prenda para estar en casa
BATE|Palo de béisbol
BAUL|Arca para guardar ropa
BAZO|Órgano junto al estómago
BECA|Ayuda para estudiar
BETA|Segunda letra griega
BICI|Vehículo de pedales
BIEN|De forma correcta
BODA|Ceremonia de los novios
BONO|Vale para varios viajes
BOYA|Flotador atado al fondo
BUDA|Fundador de una religión oriental
BUHO|Ave nocturna de ojos grandes
CASI|Por poco
CAYO|Islote del Caribe
CAZA|Actividad del que busca presas
CHAL|Prenda para cubrir los hombros
CHEF|Jefe de cocina
CHIP|Pieza de los ordenadores
CLIP|Alambre que sujeta papeles
CLON|Copia genética idéntica
CLUB|Asociación deportiva o social
CONO|Figura de un cucurucho
CRUZ|Dos líneas que se cortan
CUBA|Isla del Caribe; tonel
CUCO|Pájaro de algunos relojes
DAGA|Arma blanca de hoja corta
DATO|Información concreta
DEMO|Versión de prueba
DIEZ|Nota máxima
DIVA|Cantante famosa y caprichosa
DOMO|Cúpula
EDEN|Paraíso terrenal
ELFO|Ser de orejas puntiagudas
ENTE|Ser; organismo
ESTE|Por donde sale el sol
ETER|Antiguo anestésico
FAMA|Lo que tienen las estrellas
FETO|Ser que aún no ha nacido
FIEL|Leal
FILM|Película
FLAN|Postre de huevo que tiembla
FORO|Plaza romana; lugar de debate
FOSA|Hoyo para enterrar
FOSO|Rodea el castillo
GALA|Fiesta de etiqueta
GEMA|Piedra preciosa
GIRA|Serie de conciertos por ciudades
GOLF|Deporte con dieciocho hoyos
GONG|Disco de metal que se golpea
GOZO|Alegría intensa
GRUA|Máquina que levanta cargas
GUIA|Acompaña a los turistas
GURU|Maestro espiritual
HALO|Círculo de luz
HENO|Hierba seca para el ganado
HIJO|Lo es Caín de Adán
HIPO|Se quita con un susto
HOLA|Saludo
HUIR|Escapar
INCA|Pueblo de Machu Picchu
IRAN|País cuya capital es Teherán
IRIS|Parte de color del ojo
JADE|Piedra verde muy apreciada en China
JAZZ|Música nacida en Nueva Orleans
JUDO|Arte marcial de derribos
LEAL|Que no traiciona
LIGA|Competición por jornadas
LILA|Morado claro
LISO|Sin arrugas
LODO|Barro
LONA|Tela del circo o del ring
LORD|Título de la nobleza inglesa
LOTO|Flor sagrada de Egipto
LUTO|Duelo que se viste de negro
MANI|Cacahuete, en América
MAYA|Pueblo de Chichén Itzá
MAYO|Mes de las flores
MAZO|Martillo grande de madera
MECA|Ciudad santa del islam
MIAU|Lo dice el gato
MISA|Ceremonia de los domingos
MOCO|Sale de la nariz
MOHO|Hongo del pan viejo
MOLE|Salsa mexicana con cacao
MORA|Fruto negro de la zarza
MOTA|Partícula de polvo
MOZO|Joven; camarero
MULA|Hija de burro y yegua
NANA|Canción de cuna
NATA|Crema blanca de la leche
NEON|Gas de los letreros luminosos
NULO|Sin validez
OCHO|Patas de una araña
ODIO|Lo contrario del amor
OGRO|Shrek es uno
OIDO|Sentido del músico
OLER|Usar la nariz
ONCE|Jugadores de un equipo de fútbol
ONZA|Porción de una tableta de chocolate
OPIO|Droga de la adormidera
ORAL|Hablado, no escrito
ORAR|Rezar
OTRO|Distinto
OVAL|Con forma de huevo
PAGO|Entrega de dinero
PAIS|Francia o Italia, por ejemplo
PASE|Entrega del balón a un compañero
PATE|Pasta de hígado para untar
PEON|Pieza más débil del ajedrez
PEOR|Menos bueno
PITO|Silbato
PONI|Caballo pequeño
POPA|Parte trasera del barco
PURO|Sin mezcla; cigarro
QUID|Clave de la cuestión
RAJA|Corte; tajada de melón
RARO|Poco común
RASO|Tela brillante; sin nubes
RAYA|Pez plano; línea
RAZA|El galgo o el caniche, en perros
REIR|Celebrar un chiste
REJA|Barras de una ventana
REZO|Oración
RIFA|Sorteo con papeletas
RIMA|La hay entre «gato» y «pato»
RITO|Ceremonia con reglas
ROBO|Delito del ladrón
ROJO|Color de la sangre
ROMA|Capital de Italia
RUDO|Tosco, brusco
RUIN|Malvado y mezquino
RUSO|Idioma de Tolstói
SAGA|Historia de varias generaciones
SANO|Sin enfermedades
SECO|Sin agua
SEDE|Domicilio de una organización
SENA|Río de París
SEXO|Masculino o femenino
SIEN|Lado de la frente
SILO|Almacén de grano
SINO|Destino
SOGA|Cuerda gruesa
SOJA|Legumbre del tofu
SOLO|Sin compañía
SOSO|Falto de sal
SUMA|Dos más dos
TABU|De eso no se habla
TASA|Tributo por un servicio
TAXI|Coche con taxímetro
TEMA|Asunto
TEST|Examen de respuestas marcadas
TIMO|Engaño para sacar dinero
TIPO|Clase; individuo
TIRO|Disparo
TODO|Lo contrario de nada
TOGA|Vestidura del juez
TOMO|Volumen de una enciclopedia
TONO|Altura de un sonido
TOPE|Límite máximo
TRES|Lados de un triángulo
TRIO|Grupo de músicos menor que un cuarteto
UNIR|Juntar
USAR|Emplear
VALE|De acuerdo
VARA|Palo largo y delgado
VERA|Orilla; planta aloe ...
VETA|Franja de la madera o el mármol
VETO|Derecho a prohibir
VIGA|Barra que sostiene el techo
VIVO|Que no ha muerto
VUDU|Magia de muñecos y alfileres
YANG|Compañero del yin
YATE|Barco de recreo lujoso
YESO|Con él se escayola un brazo
YETI|Abominable hombre de las nieves
YODO|Desinfectante marrón
YOGA|Disciplina de posturas de la India
ZETA|Última letra
OTAN|Alianza militar atlántica
GOYA|Pintor de «La maja desnuda»
DALI|Pintor de los relojes blandos
NILO|Río de Egipto
PERU|País cuya capital es Lima
KIWI|Fruta verde de piel peluda
TOFU|Queso de soja
SARI|Vestido de las mujeres indias
KOALA|Marsupial que come eucalipto
SUSHI|Arroz japonés con pescado crudo
PIZZA|Se pide margarita o cuatro quesos
KARMA|Lo que haces, te vuelve
KAYAK|Canoa de los inuit
JAPON|País del sol naciente
PARIS|Ciudad de la torre Eiffel
CHILE|País alargado de Sudamérica
INDIA|País del Taj Mahal
AGUDO|Sonido opuesto al grave
APICE|Punta o extremo superior
ARAÑA|Teje su tela
ARCON|Arca grande
ARIES|Primer signo del zodiaco
BARCA|Embarcación pequeña
BEMOL|Baja medio tono la nota
BETUN|Crema para los zapatos
BIDON|Recipiente para gasolina
BILIS|La fabrica el hígado
BLUES|Música triste afroamericana
BOMBO|Tambor grande
BOZAL|Impide que el perro muerda
BRASA|Carbón encendido
CAOBA|Madera rojiza muy apreciada
CAQUI|Fruta de otoño; color militar
CARGO|Puesto; cobro en la cuenta
CARPA|Pez de estanque; toldo del circo
CASPA|Escamas del pelo
CASTA|Grupo social cerrado
CATRE|Cama humilde y estrecha
CAÑON|Desfiladero; arma de los piratas
CELTA|Pueblo de los druidas
CERCO|Asedio
CETRO|Bastón del rey
CHELO|Violín grande, entre las rodillas
CICLO|Serie que vuelve a empezar
CIEGO|Que no puede ver
CINCO|Dedos de una mano
CLASE|Aula; lección
CLERO|Conjunto de los curas
COFRE|Donde está el tesoro
COLMO|Lo máximo que se puede aguantar
COLON|Llegó a América en 1492
COMIC|Historieta con viñetas
COMUN|Compartido por todos
COPIA|Lo que sale de la fotocopiadora
COPLA|Canción popular española
CORTO|De poca longitud
COSTO|Precio
COÑAC|Licor francés
CREDO|Oración que resume la fe
CRUDO|Sin cocinar
CRUEL|Que disfruta haciendo daño
CUPON|Lo vende la ONCE
CURRY|Mezcla de especias india
DALIA|Flor de jardín, nacional de México
DANZA|Baile
DEBIL|Sin fuerza
DEBUT|Primera actuación
DICHA|Felicidad
DIETA|Régimen para adelgazar
DIOSA|Venus o Atenea
DIVAN|Sofá del psicoanalista
DOCIL|Fácil de educar
DOLAR|Moneda estadounidense
DOLOR|Lo calma un analgésico
DORSO|Reverso
DOSIS|Cantidad de medicina
DRAMA|Obra teatral seria
DUCHA|Baño rápido, de pie
DUETO|Canción a dos voces
DUQUE|Noble por encima del marqués
ELITE|Minoría selecta
EPICO|Propio de héroes
EPOCA|Periodo de la historia
ESQUI|Deporte de nieve
ETICA|Trata del bien y del mal
EXODO|Salida masiva de un pueblo
EXTRA|Figurante de cine
FACIL|Que no cuesta esfuerzo
FALSO|Que no es verdad
FAROL|Luz de la calle; engaño del póker
FATAL|Muy mal
FAVOR|Ayuda sin cobrar
FECHA|Día, mes y año
FELIZ|Contento
FEMUR|Hueso más largo del cuerpo
FENIX|Ave que renace de sus cenizas
FEROZ|Como el lobo de los cuentos
FICHA|Pieza del parchís
FIDEO|Pasta fina de la sopa
FILON|Veta de mineral
FLOJO|Poco apretado
FLUJO|Corriente
FOBIA|Miedo irracional
FRASE|Oración con sentido
FRUTO|Lo da el árbol
FUSIL|Arma larga del soldado
GALAN|Protagonista seductor
GANGA|Compra muy barata
GARZA|Ave zancuda de cuello largo
GASTO|Lo contrario de ingreso
GENTE|Personas
GESTO|Movimiento de la cara o la mano
GNOMO|Enano de jardín
GOLPE|Lo que das con el martillo
GORRO|Lo lleva el bañista en la piscina
GRADO|Unidad de temperatura
GRAPA|Une papeles
GRASA|La que sobra al engordar
GRAVE|Serio; sonido bajo
GRIPE|Se previene con vacuna en otoño
GRITO|Cuadro famoso de Munch
GUAPO|Bien parecido
GUSTO|Sentido de la lengua
HABIL|Mañoso
HELIO|Gas de los globos que vuelan
HEROE|Protagonista valiente
HONGO|Seta; sombrero redondo
HORCA|Instrumento de ejecución con soga
HOTEL|Alojamiento con estrellas
HUIDA|Fuga
ICONO|Dibujito de la pantalla
IDOLO|Lo adoran sus fans
IGUAL|Sin diferencia
ILESO|Sin un rasguño
INGLE|Donde el muslo se une al vientre
JAMON|Pata de cerdo curada
JEQUE|Jefe árabe
JEREZ|Vino andaluz
JERGA|Lenguaje de un grupo
JUNIO|Mes en que empieza el verano
JUSTO|Que da a cada uno lo suyo
LAPIZ|Escribe y se borra
LAPSO|Espacio de tiempo
LARVA|Fase anterior a la mariposa
LATIN|Lengua de Julio César
LATON|Aleación de cobre y cinc
LECHO|Cama; fondo del río
LEJIA|Blanquea la ropa
LEJOS|A gran distancia
LENTE|Cristal de las gafas
LICOR|Bebida alcohólica dulce
LIDER|El que va primero
LIMBO|Baile bajo una barra
LINCE|Felino en peligro, de gran vista
LIRIO|Flor morada o blanca
LISTO|Inteligente; preparado
LITIO|Metal de las baterías
LLENO|Donde no cabe más
LUGAR|Sitio
LUNAR|Mancha de la piel; de la Luna
MAFIA|Organización criminal siciliana
MAGMA|Roca fundida bajo tierra
MAMUT|Elefante prehistórico con lana
MANSO|Dócil
MANTO|Capa de la Virgen
MATIZ|Diferencia pequeña de color
MAYOR|De más edad
MENTA|Hierba de los chicles
METAL|Hierro o cobre
MIOPE|Ve mal de lejos
MISIL|Proyectil teledirigido
MITAD|Cincuenta por ciento
MONJA|Vive en un convento
MORSA|Foca de grandes colmillos
MORSE|Código de puntos y rayas
MOSCA|Insecto que ronda la comida
MOTEL|Alojamiento de carretera
MOTIN|Rebelión a bordo
MOVIL|Teléfono de bolsillo
MUECA|Cara de burla
MUGRE|Suciedad
MUSGO|Verde del belén
MUSLO|Parte alta de la pierna
NADIE|Ninguna persona
NAVAL|De los barcos
NAVIO|Barco grande
NECIO|Tonto
NICHO|Hueco en la pared del cementerio
NIETO|Hijo del hijo
NINFA|Diosa menor de los bosques
NOGAL|Árbol de las nueces
NORMA|Regla
NUNCA|Jamás
OMEGA|Última letra griega
OPERA|Teatro cantado
ORUGA|Será mariposa
OSTRA|Guarda la perla
OZONO|Capa que nos protege del sol
PANDA|Oso que come bambú
PANEL|Tablero informativo
PARDO|Color del oso
PARTO|Nacimiento de un bebé
PASTA|Macarrones o espaguetis
PATIN|Zapato con ruedas
PAVOR|Terror
PEAJE|Se paga en la autopista
PELEA|Riña
PESTE|Epidemia medieval; mal olor
PIOJO|Parásito del pelo
PITON|Serpiente que aprieta
PLACA|La lleva el sheriff
PLANO|Mapa de una ciudad
PODIO|Tiene tres escalones
POEMA|Obra en verso
POETA|Escribe versos
POLLO|Cría de la gallina
POMPA|Burbuja de jabón
POTRO|Caballo joven
PRIMO|Hijo de mi tío
PUDOR|Vergüenza de estar desnudo
PULPA|Carne de la fruta
PULSO|Se toma en la muñeca
PUNTO|Cierra la frase
PUÑAL|Arma de Bruto contra César
QUEJA|Protesta
QUIZA|Tal vez
RAZON|Motivo; la tiene quien acierta
REHEN|Retenido a cambio de un rescate
REINA|Pieza más poderosa del ajedrez
RESTO|Lo que queda
RIVAL|Adversario
RIÑON|Órgano que filtra la sangre
ROBOT|Máquina que imita a las personas
ROLLO|Tubo de papel; aburrimiento
RUBIO|De pelo dorado
RUBOR|Color de la vergüenza
RUEDO|Arena de la plaza de toros
RUGBY|Deporte con balón ovalado
RUIDO|Molesta a los vecinos
RUMOR|Noticia sin confirmar
SAGAZ|Astuto
SAMBA|Baile del carnaval de Río
SAUNA|Baño de vapor finlandés
SELLO|Se pega en el sobre
SERIO|Que no se ríe
SIETE|Días de la semana
SIGNO|Leo o Tauro
SIMIO|Mono
SORDO|Que no oye
SUCIO|Que necesita un lavado
SUDOR|Moja la camiseta del atleta
SUECO|De Estocolmo
SUELA|Parte del zapato que pisa
SUERO|Líquido del gotero
SUSTO|Quita el hipo
SUTIL|Delicado, poco evidente
TACON|Alza el zapato
TACTO|Sentido de las manos
TALCO|Polvos para el bebé
TALON|Punto débil de Aquiles
TANGO|Baile de Buenos Aires
TAREA|Deberes
TAROT|Cartas para adivinar
TARRO|Bote de mermelada
TAURO|Signo del toro
TEJON|Mamífero de cara a rayas
TELON|Se levanta al empezar la función
TEXTO|Conjunto de palabras escritas
TIESO|Rígido
TIFON|Huracán de Asia
TIMON|Dirige el barco
TONEL|Donde envejece el vino
TONTO|Poco listo
TORAX|Pecho
TORPE|Que tropieza con todo
TORSO|Estatua sin cabeza ni brazos
TOTEM|Poste tallado de los nativos americanos
TRAGO|Sorbo
TRAMA|Argumento
TRATO|Acuerdo
TRECE|Número de la mala suerte
TRIPA|Barriga
TROZO|Pedazo
TUTOR|Profesor encargado de un grupo
UNICO|Que no hay otro
VACIO|Sin nada dentro
VAINA|Funda de la espada
VASCO|De Bilbao
VEJEZ|Última etapa de la vida
VELLO|Pelo corto del cuerpo
VELOZ|Rápido
VENTA|Posada del Quijote
VERBO|Palabra que se conjuga
VERJA|Valla de hierro
VICIO|Mala costumbre
VIDEO|Lo grabas con el móvil
VIEJO|De mucha edad
VILLA|Casa con jardín
VIRGO|Signo tras Leo
VISON|Animal de abrigos caros
VISTA|Sentido de los ojos
VITAL|Imprescindible
VIUDO|Perdió a su esposa
VORAZ|Que come con ansia
VUELO|Viaje en avión
YERNO|Marido de la hija
YOGUR|Lácteo que se toma con cuchara
ZOMBI|Muerto viviente
ÑANDU|Avestruz de América
"""
def plain(s):
    s = s.upper().replace("Ñ", "\0")
    return "".join(c for c in unicodedata.normalize("NFD", s) if not unicodedata.combining(c)).replace("\0", "Ñ")

path = Path("Quizzy/Games/Data/natural_clues.json")
clues = json.loads(path.read_text())
have = {w for w, _ in clues}
new = 0
for line in ADD.split("\n"):
    if not line: continue
    word, clue = line.split("|")
    if word in have: continue
    assert re.fullmatch("[A-ZÑ]{3,6}", word), word
    assert word not in re.findall("[A-ZÑ]+", plain(clue)), (word, clue)
    assert len(clue) <= 45, (word, clue)
    clues.append([word, clue]); have.add(word); new += 1
path.write_text(json.dumps(clues, ensure_ascii=False, indent=0))
print("añadidas", new, "total", len(clues))
