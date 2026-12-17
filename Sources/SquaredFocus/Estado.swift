import AppKit
import Nucleo
import Observation
import UniformTypeIdentifiers

@MainActor @Observable
final class Estado {
    private(set) var datos = Datos()
    private(set) var activa: Sesion?
    /// Cambia cada segundo durante una sesión; las vistas se pintan con esta hora.
    private(set) var ahora: Date
    /// Si hay algo aquí, los datos no se pueden leer o guardar y no se deja empezar.
    private(set) var problema: String?
    private(set) var aviso: String?

    /// Texto corto que sustituye unos segundos al tiempo en la barra de menús.
    private(set) var mensaje: String?
    /// Sesión recién terminada, a falta de decir qué tal ha ido.
    private(set) var porValorar: Sesion?

    let bloqueo: Bloqueo
    /// Las que se pueden elegir en la lista. Se buscan al abrirla.
    private(set) var apps: [AppInstalada] = []
    let silencio: Silencio
    /// Si el atajo del silencio está en la app Atajos. Vacío mientras no se sabe.
    private(set) var atajoListo: Bool?
    @ObservationIgnored private let buscarAtajo: () async -> Bool

    @ObservationIgnored private var almacen: Almacen?
    @ObservationIgnored private let reloj: () -> Date
    /// Si hay alguien delante: Mac desbloqueado y pantalla encendida.
    @ObservationIgnored private let presente: () -> Bool
    @ObservationIgnored private var temporizador: Timer?
    @ObservationIgnored private var ultimoGuardado = Date.distantPast
    @ObservationIgnored private var ultimoLatido: Date?
    @ObservationIgnored private var borrarMensaje: Task<Void, Never>?
    @ObservationIgnored private var despierto: NSObjectProtocol?

    init(carpeta: URL, reloj: @escaping () -> Date = Date.init, presente: @escaping () -> Bool = Presencia.hayAlguien,
         ordenar: @escaping (String) async -> String? = Atajo.ejecutar, buscarAtajo: @escaping () async -> Bool = Atajo.instalado,
         bloqueo: Bloqueo? = nil) {
        self.reloj = reloj; self.presente = presente; self.buscarAtajo = buscarAtajo
        self.bloqueo = bloqueo ?? Bloqueo()
        silencio = Silencio(carpeta: carpeta, ejecutar: ordenar)
        ahora = reloj()
        silencio.alFallar = { [weak self] in self?.falloDeSilencio($0) }
        silencio.arrancar()
        self.bloqueo.alIntentar = { [weak self] id in
            guard self?.configuracion.registrarIntentos != false else { return }
            self?.conSesion { $0.intentos.append(IntentoApertura(app: id, hora: $1)) }
        }
        do {
            let a = try Almacen(carpeta: carpeta)
            let leido = try a.cargar()
            almacen = a; datos = leido.datos
            elegirSiFalta()
            if let apartado = leido.apartado {
                aviso = String(localized: "El historial estaba dañado. ")
                    + (leido.copia == nil ? "" : String(localized: "He recuperado la última copia diaria. "))
                    + String(localized: "El archivo dañado sigue en «\(apartado.lastPathComponent)».")
            }
            recuperarSesion()
        } catch ErrorAlmacen.versionPosterior {
            problema = String(localized: "Tus datos son de una versión más nueva de Squared Focus. Actualiza la app para usarlos.")
        } catch {
            problema = String(localized: "No se pueden leer los datos: \(error.localizedDescription)")
        }
        comprobarAtajo()
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.suspender() }
            }
    }

    // MARK: Sesión

    var puedeEmpezar: Bool { problema == nil && activa == nil && etiquetaElegida != nil }

    func empezar() {
        guard puedeEmpezar, let e = etiquetaElegida else { return }
        ahora = reloj(); ultimoLatido = ahora
        porValorar = nil; aviso = nil
        let c = datos.configuracion
        cambiarActiva(Sesion(etiqueta: e.id, modo: c.modo, duracionPrevista: Double(c.minutos) * 60,
                             bloqueo: c.bloqueo && c.bloqueadas?.isEmpty == false, silencio: atajoListo != false, seguir: c.seguir ?? false, inicio: ahora))
    }

    func pausar() { conSesion { $0.pausar($1) } }
    func reanudar() { conSesion { $0.reanudar($1) } }
    func finalizar() { conSesion { $0.finalizar($1) } }
    /// Tapa cerrada o Mac dormido. Sigue sola al volver (ver `latido`).
    func suspender() { conSesion { $0.suspender($1) } }

    func valorar(_ nota: Int?) {
        if let nota, let i = datos.sesiones.firstIndex(where: { $0.id == porValorar?.id }) {
            datos.sesiones[i].valoracion = nota
            guardar()
        }
        porValorar = nil
    }

    /// Con una sesión en marcha la app no se cierra: avisa y sigue.
    func avisarDeQueSigue() {
        aviso = String(localized: "Tienes una sesión en marcha. Finalízala para poder salir.")
    }

    /// Al apagar el Mac a mitad de sesión: se guarda la hora para poder recuperarla.
    func guardarAntesDeSalir() {
        suspender()
        temporizador?.invalidate(); temporizador = nil // sin latido, que reanudaría la sesión mientras se cierra
    }

    // MARK: Bloqueo

    /// Al activarlo por primera vez se marcan las sugeridas que estén instaladas. Devuelve si hay que enseñar la lista.
    func activarBloqueo(_ si: Bool) -> Bool {
        configuracion.bloqueo = si
        guard si, configuracion.bloqueadas == nil else { return false }
        buscarApps()
        return true
    }

    func buscarApps() {
        Task {
            apps = await Task.detached { Bloqueables.buscar(en: Bloqueables.carpetas) }.value
            if configuracion.bloqueadas == nil {
                configuracion.bloqueadas = apps.map(\.id).filter(Bloqueables.sugeridas.contains).sorted()
            }
        }
    }

    func estaBloqueada(_ id: String) -> Bool { configuracion.bloqueadas?.contains(id) ?? false }
    func bloquear(_ id: String, _ si: Bool) {
        var b = Set(configuracion.bloqueadas ?? [])
        if si { b.insert(id) } else { b.remove(id) }
        configuracion.bloqueadas = b.sorted()
    }

    // MARK: Silencio

    /// En las pausas y con la tapa cerrada vuelven las notificaciones y las apps.
    private var concentrando: Bool { activa.map { !$0.enPausa && !$0.suspendida } ?? false }

    private func falloDeSilencio(_ f: Silencio.Fallo) {
        switch f {
        case .alPoner:
            conSesion { s, _ in s.silencio = false } // la sesión sigue, y queda apuntado que fue sin silencio
            aviso = String(localized: "No he podido silenciar las notificaciones. La sesión sigue sin silencio.")
        case .alQuitar:
            aviso = String(localized: "No he podido quitar No molestar. Quítalo tú desde el Centro de control.")
        }
        comprobarAtajo()
    }

    /// El silencio va siempre: solo falta saber si el atajo está en la app Atajos.
    func comprobarAtajo() {
        Task { atajoListo = await buscarAtajo() }
    }

    /// Abre el atajo y espera a que se pulse «Añadir», hasta cinco minutos.
    func instalarAtajo() {
        Atajo.instalar()
        Task {
            for _ in 0..<150 where atajoListo != true {
                try? await Task.sleep(for: .seconds(2))
                atajoListo = await buscarAtajo()
            }
        }
    }

    private func latido() {
        conSesion { [presente] s, ahora in
            s.avanzar(hasta: ahora)
            if s.suspendida, presente() { s.reanudar(ahora) }
        }
    }

    private func conSesion(_ cambio: (inout Sesion, Date) -> Void) {
        ahora = reloj()
        guard var s = activa else { return }
        let antes = s
        // Si ha habido un hueco largo, el Mac ha estado dormido sin avisar: ese rato no cuenta.
        if let u = ultimoLatido, ahora.timeIntervalSince(u) > 120 { s.suspender(u) }
        let previa = ultimoLatido ?? ahora
        ultimoLatido = ahora
        s.avanzar(hasta: ahora)
        let acabaSola = !s.enCurso
        cambio(&s, ahora)

        // Solo hay tres mensajes: pausa, fin de la pausa y fin del tiempo.
        if !antes.enPausa, s.enPausa {
            decir("En pausa")
        } else if antes.enPausa, s.enCurso, !s.enPausa, !s.suspendida, antes.pausaRestante(ahora) == 0 {
            decir(String(localized: "Fin de la pausa"), sonido: true)
        } else if antes.enPausa, !s.enPausa {
            mensaje = nil // vuelta a mano: que no se quede puesto «En pausa»
        } else if s.enCurso, antes.extra(previa) == nil, s.extra(ahora) != nil {
            decir(String(localized: "¡Completada!")) // sin sonido, para no interrumpir
        }

        if !s.enCurso {
            terminar(s); porValorar = s
            if acabaSola { decir(String(localized: "¡Completada!"), sonido: true) }
        }
        else if s != antes || ahora.timeIntervalSince(ultimoGuardado) >= 30 { cambiarActiva(s) }
    }

    private func decir(_ texto: String, sonido: Bool = false) {
        mensaje = texto
        if sonido { NSSound(named: "Glass")?.play() }
        borrarMensaje?.cancel()
        borrarMensaje = Task { [weak self] in
            try? await Task.sleep(for: .seconds(6))
            if !Task.isCancelled { self?.mensaje = nil }
        }
    }

    private func cambiarActiva(_ s: Sesion) {
        activa = s
        ultimoGuardado = ahora
        intentar { try almacen?.guardarActiva(SesionActiva(sesion: s, ultimaSenal: ahora)) }
        mantenerDespierto(!s.suspendida)
        silencio.pedir(s.silencio && concentrando)
        bloqueo.pedir(s.bloqueo && concentrando ? Set(configuracion.bloqueadas ?? []) : [], notificaciones: s.silencio && concentrando)
        guard temporizador == nil else { return }
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.latido() } }
        t.tolerance = 0.1
        RunLoop.main.add(t, forMode: .common)
        temporizador = t
    }

    /// Durante la sesión el Mac no se duerme solo: si estudias en papel, no se pausaría sin querer.
    /// La pantalla sí se puede apagar, y cerrar la tapa lo duerme igual.
    private func mantenerDespierto(_ si: Bool) {
        if si, despierto == nil {
            despierto = ProcessInfo.processInfo.beginActivity(options: .userInitiated, reason: "Sesión de concentración")
        } else if !si, let d = despierto {
            ProcessInfo.processInfo.endActivity(d); despierto = nil
        }
    }

    /// Primero se guarda en el historial y luego se quita la activa: si algo falla en medio, no se pierde.
    private func terminar(_ s: Sesion) {
        temporizador?.invalidate(); temporizador = nil
        mantenerDespierto(false)
        activa = nil; ultimoLatido = nil; mensaje = nil
        silencio.pedir(false)
        bloqueo.pedir([])
        if !datos.sesiones.contains(where: { $0.id == s.id }) { datos.sesiones.append(s) }
        if guardar() { intentar { try almacen?.guardarActiva(nil) } }
    }

    private func recuperarSesion() {
        guard let g = almacen?.cargarActiva() else { return }
        guard !datos.sesiones.contains(where: { $0.id == g.sesion.id }) else {
            intentar { try almacen?.guardarActiva(nil) }; return
        }
        var s = g.sesion
        s.recuperar(ultimaSenal: g.ultimaSenal, ahora: ahora)
        if s.enCurso { cambiarActiva(s) } else {
            terminar(s); porValorar = s
            aviso = String(localized: "La app se cerró durante la sesión. La he guardado hasta ese momento.")
        }
    }

    // MARK: Configuración y etiquetas

    var gruposVisibles: [Grupo] { datos.grupos.filter { !$0.archivado } }
    /// Sin las archivadas ni las de un grupo archivado.
    var etiquetasVisibles: [Etiqueta] {
        let ocultos = Set(datos.grupos.filter(\.archivado).map(\.id))
        return datos.etiquetas.filter { e in !e.archivada && !(e.grupo.map(ocultos.contains) ?? false) }
    }
    func etiquetas(de grupo: UUID?) -> [Etiqueta] { etiquetasVisibles.filter { $0.grupo == grupo } }
    var etiquetaElegida: Etiqueta? { etiquetasVisibles.first { $0.id == datos.configuracion.etiqueta } }
    func etiqueta(_ id: UUID) -> Etiqueta? { datos.etiquetas.first { $0.id == id } }
    func nombre(_ id: UUID) -> String { etiqueta(id)?.nombre ?? String(localized: "sin etiqueta") }

    var configuracion: Configuracion {
        get { datos.configuracion }
        set { guard newValue != datos.configuracion else { return }
            datos.configuracion = newValue; guardarConfiguracion()
        }
    }

    func nombreValido(_ nombre: String, salvo id: UUID? = nil) -> String? {
        let n = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        let repetido = datos.etiquetas.contains { $0.id != id && $0.nombre.localizedCaseInsensitiveCompare(n) == .orderedSame }
        return n.isEmpty || repetido ? nil : n
    }

    @discardableResult
    func crearEtiqueta(_ nombre: String, grupo: UUID? = nil) -> Bool {
        guard problema == nil, let n = nombreValido(nombre) else { return false }
        let usados = etiquetasVisibles.map(\.color)
        let color = Paleta.nombres.min { a, b in usados.count { $0 == a } < usados.count { $0 == b } }
        datos.etiquetas.append(Etiqueta(nombre: n, color: color ?? "azul", grupo: grupo))
        elegirSiFalta()
        guardar()
        return true
    }

    func nombreDeGrupoValido(_ nombre: String, salvo id: UUID? = nil) -> String? {
        let n = nombre.trimmingCharacters(in: .whitespacesAndNewlines)
        let repetido = datos.grupos.contains { $0.id != id && $0.nombre.localizedCaseInsensitiveCompare(n) == .orderedSame }
        return n.isEmpty || repetido ? nil : n
    }

    @discardableResult
    func crearGrupo(_ nombre: String) -> Bool {
        guard problema == nil, let n = nombreDeGrupoValido(nombre) else { return false }
        datos.grupos.append(Grupo(nombre: n))
        guardar()
        return true
    }

    func cambiarGrupo(_ id: UUID, _ cambio: (inout Grupo) -> Void) {
        guard let i = datos.grupos.firstIndex(where: { $0.id == id }) else { return }
        cambio(&datos.grupos[i])
        elegirSiFalta()
        guardar()
    }

    /// Solo quita el grupo: sus asignaturas se quedan, sin grupo.
    func quitarGrupo(_ id: UUID) {
        for i in datos.etiquetas.indices where datos.etiquetas[i].grupo == id { datos.etiquetas[i].grupo = nil }
        datos.grupos.removeAll { $0.id == id }
        guardar()
    }

    /// Si la asignatura elegida se ha archivado o no hay ninguna, se queda la primera visible.
    private func elegirSiFalta() {
        guard etiquetaElegida == nil, let primera = etiquetasVisibles.first else { return }
        datos.configuracion.etiqueta = primera.id
        guardarConfiguracion()
    }

    func cambiarEtiqueta(_ id: UUID, _ cambio: (inout Etiqueta) -> Void) {
        guard let i = datos.etiquetas.firstIndex(where: { $0.id == id }) else { return }
        cambio(&datos.etiquetas[i])
        elegirSiFalta()
        guardar()
    }

    var sumadoHoy: TimeInterval {
        Historial.sumado(datos.sesiones, en: Historial.dia(ahora))
    }

    // MARK: Historial

    var sesionesTerminadas: [Sesion] { datos.sesiones.filter { !$0.enCurso } }
    var sumadoSemana: TimeInterval { Historial.sumado(datos.sesiones, en: Historial.semana(ahora)) }

    /// Para corregir una sesión guardada con la asignatura equivocada.
    func cambiarAsignatura(deSesion id: UUID, a etiqueta: UUID) {
        guard let i = datos.sesiones.firstIndex(where: { $0.id == id }), datos.sesiones[i].etiqueta != etiqueta else { return }
        datos.sesiones[i].etiqueta = etiqueta
        guardar()
    }

    /// Borra una sesión del historial. Sigue en las copias diarias de `copias/` durante 14 días.
    func borrarSesion(_ id: UUID) {
        datos.sesiones.removeAll { $0.id == id }
        if porValorar?.id == id { porValorar = nil }
        guardar()
    }

    /// Guarda el historial en CSV donde se elija. No sale nada del Mac si no lo eliges tú.
    func exportar() {
        let csv = Historial.csv(datos.sesiones, nombre: nombre)
        let panel = NSSavePanel()
        panel.title = String(localized: "Exportar historial")
        panel.nameFieldStringValue = "Squared Focus \(Date().formatted(.iso8601.year().month().day())).csv"
        panel.allowedContentTypes = [.commaSeparatedText]
        panel.level = .popUpMenu
        NSApp.activate()
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try csv.write(to: url, atomically: true, encoding: .utf8) }
        catch { aviso = String(localized: "No se ha podido exportar: \(error.localizedDescription)") }
    }

    // MARK: Ajustes

    var carpetaDatos: URL? { almacen?.carpeta }

    func mostrarDatos() {
        guard let c = almacen?.carpeta else { return }
        NSWorkspace.shared.open(c)
    }

    /// Lo manda todo a la Papelera y deja la app como recién instalada. Solo sin sesión en marcha.
    func borrarTodo() {
        guard activa == nil, let a = almacen else { return }
        do {
            try a.borrarTodo(salvo: ["silencio-puesto"])
            datos = Datos(); porValorar = nil; aviso = nil; apps = []
        } catch {
            aviso = String(localized: "No se ha podido borrar: \(error.localizedDescription)")
        }
    }

    /// Al abrir el panel sin sesión, para que «Hoy» no se quede en el día anterior.
    func refrescar() { if activa == nil { ahora = reloj() } else { latido() } }
    func quitarAviso() { aviso = nil }

    private func guardarConfiguracion() { intentar { try almacen?.guardarConfiguracion(datos.configuracion) } }

    @discardableResult
    private func guardar() -> Bool { intentar { try almacen?.guardar(datos) } }

    @discardableResult
    private func intentar(_ accion: () throws -> Void) -> Bool {
        do { try accion(); return true } catch {
            aviso = String(localized: "No se ha podido guardar: \(error.localizedDescription)")
            return false
        }
    }
}
