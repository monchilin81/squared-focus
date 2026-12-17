import Nucleo
import SwiftUI

/// Qué hay desplegado en el panel. Empieza de cero cada vez que se abre.
@MainActor @Observable
final class Navegacion {
    var editando: Bool
    var eligiendo: Bool
    var apps: Bool
    var historial: Bool
    var ajustes: Bool
    init(editando: Bool = false, eligiendo: Bool = false, apps: Bool = false, historial: Bool = false, ajustes: Bool = false) {
        self.editando = editando; self.eligiendo = eligiendo; self.apps = apps; self.historial = historial; self.ajustes = ajustes
    }
}

struct PanelView: View {
    let estado: Estado
    let nav: Navegacion
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    private enum Pantalla { case problema, sesion, etiquetas, apps, historial, ajustes, primera, inicio }
    private var pantalla: Pantalla {
        if estado.problema != nil { .problema }
        else if estado.activa != nil { .sesion }
        else if nav.editando { .etiquetas }
        else if nav.apps { .apps }
        else if nav.historial { .historial }
        else if nav.ajustes { .ajustes }
        else if estado.etiquetasVisibles.isEmpty { .primera }
        else { .inicio }
    }

    var body: some View {
        VStack(spacing: 12) {
            Group {
                switch pantalla {
                case .problema:
                    Label(estado.problema ?? "", systemImage: "exclamationmark.triangle")
                        .fixedSize(horizontal: false, vertical: true).tarjeta()
                case .sesion:
                    if let s = estado.activa { SesionView(estado: estado, sesion: s) }
                case .etiquetas:
                    EtiquetasView(estado: estado) { nav.editando = false }
                case .apps:
                    AppsView(estado: estado) { nav.apps = false }
                case .historial:
                    HistorialView(estado: estado) { nav.historial = false }
                case .ajustes:
                    AjustesView(estado: estado) { nav.ajustes = false }
                case .primera:
                    PrimeraEtiquetaView(estado: estado) { nav.editando = true }
                case .inicio:
                    if let s = estado.porValorar { ValorarView(estado: estado, sesion: s).transition(Estilo.relevo) }
                    InicioView(estado: estado, nav: nav)
                }
            }
            .transition(Estilo.relevo)
            if let a = estado.aviso {
                HStack(alignment: .top) {
                    Text(a).font(.callout).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    Button("Cerrar aviso", systemImage: "xmark") { estado.quitarAviso() }
                        .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary)
                }
                .tarjeta().transition(Estilo.relevo)
            }
            HStack {
                Text("Hoy: \(Formato.duracion(estado.sumadoHoy))").font(.callout).foregroundStyle(.secondary)
                    .contentTransition(.numericText())
                Spacer()
                if estado.activa == nil, !nav.historial {
                    Button("Historial", systemImage: "chart.bar.xaxis") { nav.editando = false; nav.apps = false; nav.ajustes = false; nav.historial = true }
                        .labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 26)).help("Historial")
                }
                if estado.activa == nil, !nav.ajustes {
                    Button("Ajustes", systemImage: "gearshape") { nav.editando = false; nav.apps = false; nav.historial = false; nav.ajustes = true }
                        .labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 26)).help("Ajustes")
                }
                Button("Salir", systemImage: "power") { NSApp.terminate(nil) }
                    .labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 26)).help("Salir de Squared Focus")
            }
            .padding(.horizontal, 4)
        }
        .padding(14)
        .frame(width: ControladorPanel.ancho)
        .fondoPanel()
        // Después del fondo, para que crezca y encoja a la vez que lo de dentro.
        .animation(sinMovimiento ? nil : Estilo.cambio, value: pantalla)
        .animation(sinMovimiento ? nil : Estilo.cambio, value: estado.aviso)
        .animation(sinMovimiento ? nil : Estilo.cambio, value: estado.porValorar?.id)
    }
}

private struct Punto: View {
    let color: String
    var body: some View { Circle().fill(Paleta.color(color).gradient).frame(width: 10, height: 10).accessibilityHidden(true) }
}

struct InicioView: View {
    @Bindable var estado: Estado
    @Bindable var nav: Navegacion
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        VStack(spacing: 12) {
            asignatura
            SelectorCapsula(valor: $estado.configuracion.modo,
                            opciones: [(.temporizador, String(localized: "Temporizador")), (.cronometro, String(localized: "Cronómetro"))])
            // Una sola tarjeta que crece y encoge, con el contenido sujeto arriba.
            ZStack(alignment: .top) {
                if estado.configuracion.modo == .temporizador {
                    duracion.transition(Estilo.relevo)
                } else {
                    Text("Cuenta hacia arriba hasta que lo pares.").font(.callout).foregroundStyle(.secondary)
                        .transition(Estilo.relevo)
                }
            }
            .tarjeta()
            bloqueo
            silencio
            Button("Empezar") { estado.empezar() }
                .buttonStyle(BotonCapsula(principal: true))
                .keyboardShortcut(.defaultAction).disabled(!estado.puedeEmpezar)
        }
    }

    private func rotulo(_ texto: String, _ icono: String) -> some View {
        HStack(spacing: 7) { Image(systemName: icono).frame(width: 16); Text(texto) }.font(.callout).foregroundStyle(.secondary)
    }

    private var bloqueo: some View {
        let n = estado.configuracion.bloqueadas?.count ?? 0
        return VStack(spacing: 10) {
            Toggle(isOn: Binding(get: { estado.configuracion.bloqueo }, set: { si in
                cambiar { if estado.activarBloqueo(si) { nav.apps = true } }
            })) {
                rotulo(String(localized: "Bloquear apps"), "lock.fill")
            }
            .toggleStyle(Interruptor())
            if estado.configuracion.bloqueo {
                Button { cambiar { nav.apps = true } } label: {
                    HStack {
                        Text(n == 0 ? "Ninguna elegida" : n == 1 ? "1 app" : "\(n) apps")
                        Spacer()
                        Text("Elegir"); Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold))
                    }
                    .font(.callout).foregroundStyle(.secondary).contentShape(Rectangle())
                }
                .buttonStyle(.plain).transition(Estilo.relevo)
            }
        }
        .tarjeta()
    }

    /// El silencio va siempre. Solo se enseña si falta añadir el atajo.
    @ViewBuilder private var silencio: some View {
        if estado.atajoListo == false {
            VStack(alignment: .leading, spacing: 10) {
                rotulo(String(localized: "Silenciar notificaciones"), "moon.fill")
                Text("Falta un paso, solo esta vez: macOS te enseñará un atajo y tienes que pulsar «Añadir». Hasta entonces no se silencia nada.")
                    .font(.callout).fixedSize(horizontal: false, vertical: true)
                Button("Activar silencio") { estado.instalarAtajo() }.buttonStyle(BotonCapsula())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .tarjeta()
            .transition(Estilo.relevo)
        }
    }

    private var asignatura: some View {
        VStack(spacing: 2) {
            Button { cambiar { nav.eligiendo.toggle() } } label: {
                HStack(spacing: 9) {
                    Punto(color: estado.etiquetaElegida?.color ?? "gris")
                    Text(estado.etiquetaElegida?.nombre ?? String(localized: "Elige asignatura")).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                    Spacer()
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                        .rotationEffect(.degrees(nav.eligiendo ? 180 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain).accessibilityHint("Cambiar de asignatura")
            if nav.eligiendo {
                VStack(spacing: 0) {
                    Divider().padding(.vertical, 6)
                    AltoMaximo(maximo: 230) {
                        ScrollView {
                            VStack(spacing: 0) {
                                opciones(de: nil)
                                ForEach(estado.gruposVisibles) { g in
                                    if !estado.etiquetas(de: g.id).isEmpty {
                                        Text(g.nombre).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                                            .lineLimit(1).frame(maxWidth: .infinity, alignment: .leading).padding(.top, 8).padding(.bottom, 2)
                                        opciones(de: g.id)
                                    }
                                }
                            }
                        }
                        .scrollBounceBehavior(.basedOnSize)
                    }
                    fila({ Image(systemName: "slider.horizontal.3").frame(width: 10); Text("Editar asignaturas") }, accion: { nav.editando = true; nav.eligiendo = false })
                        .foregroundStyle(.secondary)
                }
                .transition(Estilo.relevo)
            }
        }
        .tarjeta()
    }

    private func opciones(de grupo: UUID?) -> some View {
        ForEach(estado.etiquetas(de: grupo)) { e in
            fila {
                Punto(color: e.color); Text(e.nombre).lineLimit(1)
                Spacer(minLength: 0)
                if e.id == estado.etiquetaElegida?.id {
                    Image(systemName: "checkmark").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                }
            } accion: { estado.configuracion.etiqueta = e.id; nav.eligiendo = false }
        }
    }

    private func fila(@ViewBuilder _ contenido: () -> some View, accion: @escaping () -> Void) -> some View {
        Button { cambiar(accion) } label: {
            HStack(spacing: 9) { contenido() }.frame(maxWidth: .infinity, alignment: .leading).frame(height: 30).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var duracion: some View {
        VStack(spacing: 12) {
            HStack {
                paso("minus", -5, String(localized: "Cinco minutos menos"))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(estado.configuracion.minutos)").font(.system(size: 44, weight: .semibold, design: .rounded))
                        .monospacedDigit().contentTransition(.numericText(value: Double(estado.configuracion.minutos)))
                    Text("min").font(.system(size: 16, weight: .medium, design: .rounded)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                paso("plus", 5, String(localized: "Cinco minutos más"))
            }
            HStack {
                ForEach([25, 45, 60, 90], id: \.self) { m in
                    Button("\(m)") { cambiar { estado.configuracion.minutos = m } }
                        .buttonStyle(BotonRedondo(lado: 36, marcado: estado.configuracion.minutos == m))
                        .accessibilityLabel(String(localized: "\(m) minutos")).frame(maxWidth: .infinity)
                }
            }
            Toggle(isOn: Binding(get: { estado.configuracion.seguir ?? false }, set: { estado.configuracion.seguir = $0 })) {
                Text("Seguir contando al acabar").font(.callout).foregroundStyle(.secondary)
            }
            .toggleStyle(Interruptor())
        }
    }

    private func paso(_ icono: String, _ cambio: Int, _ texto: String) -> some View {
        let nuevo = estado.configuracion.minutos + cambio
        return Button(texto, systemImage: icono) { cambiar { estado.configuracion.minutos = nuevo } }
            .labelStyle(.iconOnly).buttonStyle(BotonRedondo()).buttonRepeatBehavior(.enabled)
            .disabled(!Reglas.minutosTemporizador.contains(nuevo))
    }

    private func cambiar(_ accion: () -> Void) { withAnimation(sinMovimiento ? nil : Estilo.cambio, accion) }
}

struct SesionView: View {
    let estado: Estado
    let sesion: Sesion
    @State var confirmando = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        let ahora = estado.ahora
        let color = estado.etiqueta(sesion.etiqueta)?.color ?? "azul"
        let parada = sesion.enPausa || sesion.suspendida
        VStack(spacing: 12) {
            HStack(spacing: 9) {
                Punto(color: color)
                Text(estado.nombre(sesion.etiqueta)).font(.system(size: 14, weight: .semibold)).lineLimit(1)
                if sesion.bloqueo, !parada {
                    Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(.secondary)
                        .help("Apps bloqueadas").accessibilityLabel("Apps bloqueadas").transition(.opacity)
                }
                if silenciado {
                    Image(systemName: "moon.fill").font(.system(size: 11)).foregroundStyle(.secondary)
                        .help("Notificaciones silenciadas").accessibilityLabel("Notificaciones silenciadas").transition(.opacity)
                }
                Spacer()
                if parada {
                    Text("En pausa").font(.callout.weight(.medium)).foregroundStyle(.orange).transition(Estilo.relevo)
                }
            }
            .padding(.horizontal, 4)
            // Dos anillos que se funden: uno solo tendría que barrer la vuelta entera al pausar.
            ZStack {
                if let resta = sesion.pausaRestante(ahora) {
                    Anillo(progreso: resta / Reglas.pausaMaxima, color: .orange) { tiempo(ahora) }.transition(Estilo.relevo)
                } else {
                    Anillo(progreso: progreso(ahora), color: parada ? .orange : Paleta.color(color)) { tiempo(ahora) }
                        .transition(Estilo.relevo)
                }
            }
            if confirmando, sesion.seCancelaria(ahora) {
                VStack(spacing: 10) {
                    Text("Aún no llevas 10 minutos. El tiempo suma, pero la sesión se cancela con penalización.")
                        .font(.callout).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 8) {
                        Button("Cancelar sesión") { estado.finalizar() }.buttonStyle(BotonCapsula()).foregroundStyle(.red)
                        Button("Seguir") { cambiar { confirmando = false } }.buttonStyle(BotonCapsula(principal: true))
                            .keyboardShortcut(.defaultAction)
                    }
                }
                .tarjeta().transition(Estilo.relevo)
            } else {
                HStack(spacing: 8) {
                    Button(parada ? "Volver ya" : "Pausar") { cambiar { parada ? estado.reanudar() : estado.pausar() } }
                        .buttonStyle(BotonCapsula(principal: parada))
                    Button("Finalizar") {
                        if sesion.seCancelaria(ahora) { cambiar { confirmando = true } } else { estado.finalizar() }
                    }
                    .buttonStyle(BotonCapsula())
                }
                .transition(Estilo.relevo)
            }
        }
        // También cuando la pausa acaba sola, sin que nadie pulse nada.
        .animation(sinMovimiento ? nil : Estilo.cambio, value: parada)
    }

    /// Solo si lo están de verdad, según macOS.
    private var silenciado: Bool {
        switch estado.silencio.situacion { case .puesto, .ajeno: true; default: false }
    }

    /// En el cronómetro no hay un final: el anillo se llena al llegar al mínimo de 10 minutos.
    private func progreso(_ ahora: Date) -> Double {
        sesion.concentrado(hasta: ahora) / (sesion.duracionPrevista ?? Reglas.minimo)
    }

    private func tiempo(_ ahora: Date) -> some View {
        let texto = Formato.relojSesion(sesion, ahora)
        return VStack(spacing: 2) {
            Text(texto).font(.system(size: texto.count > 6 ? 32 : 42, weight: .semibold, design: .rounded)).monospacedDigit()
                .contentTransition(.numericText()).animation(sinMovimiento ? nil : Estilo.toque, value: texto)
            Text(pie(ahora)).font(.callout).foregroundStyle(.secondary)
        }
    }

    private func pie(_ ahora: Date) -> String {
        if sesion.enPausa { return String(localized: "llevas \(Formato.duracion(sesion.concentrado(hasta: ahora)))") }
        guard let prevista = sesion.duracionPrevista else { return sesion.seCancelaria(ahora) ? String(localized: "mínimo 10 min") : "concentrado" }
        return sesion.extra(ahora) == nil ? String(localized: "de \(Formato.duracion(prevista))") : String(localized: "extra, ¡completada!")
    }

    private func cambiar(_ accion: () -> Void) { withAnimation(sinMovimiento ? nil : Estilo.cambio, accion) }
}

/// Un solo clic. No obliga: se puede saltar o empezar otra sesión directamente.
struct ValorarView: View {
    let estado: Estado
    let sesion: Sesion
    var body: some View {
        let hecho = sesion.concentrado(hasta: sesion.fin ?? estado.ahora)
        VStack(spacing: 10) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("¿Te ha cundido?").font(.system(size: 14, weight: .semibold))
                    Text(String(localized: "\(Formato.duracion(hecho)) de \(estado.nombre(sesion.etiqueta))")
                         + (sesion.resultado?.penaliza == true ? String(localized: ", con penalización") : ""))
                        .font(.callout).foregroundStyle(.secondary).lineLimit(2)
                }
                Spacer(minLength: 4)
                Button("Saltar", systemImage: "xmark") { estado.valorar(nil) }
                    .labelStyle(.iconOnly).buttonStyle(.plain).foregroundStyle(.secondary).help("Saltar")
            }
            HStack(spacing: 0) {
                Text("Nada").frame(width: 46, alignment: .leading)
                ForEach(1...5, id: \.self) { n in
                    Button("\(n)") { estado.valorar(n) }.buttonStyle(BotonRedondo(lado: 30))
                        .accessibilityLabel("\(n) de 5").frame(maxWidth: .infinity)
                }
                Text("Mucho").frame(width: 46, alignment: .trailing)
            }
            .font(.callout).foregroundStyle(.secondary)
        }
        .tarjeta()
    }
}

struct PrimeraEtiquetaView: View {
    let estado: Estado
    let editar: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("¿Qué vas a estudiar?").font(.system(size: 16, weight: .semibold))
            Text("Crea tu primera asignatura. Luego podrás añadir más.").font(.callout).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            CampoNuevo(texto: String(localized: "Nueva asignatura"), validar: { estado.nombreValido($0) }) { estado.crearEtiqueta($0) }
            if !estado.datos.etiquetas.isEmpty || !estado.datos.grupos.isEmpty { Button("Ver asignaturas archivadas", action: editar).buttonStyle(.link) }
        }
        .tarjeta(14)
    }
}

/// Escribir y pulsar Intro. El botón aparece cuando hay un nombre que vale.
struct CampoNuevo: View {
    let texto: String
    let validar: (String) -> String?
    let crear: (String) -> Void
    @State private var nombre = ""
    var body: some View {
        let vacio = nombre.trimmingCharacters(in: .whitespaces).isEmpty, vale = validar(nombre) != nil
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 9) {
                Image(systemName: "plus").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary).frame(width: 10)
                TextField(texto, text: $nombre).textFieldStyle(.plain).onSubmit(hecho)
                Button("Añadir", action: hecho).buttonStyle(.plain).foregroundStyle(Color.accentColor).fontWeight(.medium)
                    .opacity(vale ? 1 : 0).disabled(!vale)
            }
            .frame(height: 32)
            if !vacio, !vale { Text("Ese nombre ya existe.").font(.callout).foregroundStyle(.secondary) }
        }
    }
    private func hecho() { if validar(nombre) != nil { crear(nombre); nombre = "" } }
}

/// Un nombre que se cambia escribiendo encima.
struct NombreEditable: View {
    let actual: String
    let validar: (String) -> String?
    let guardar: (String) -> Void
    @State private var nombre: String
    @FocusState private var escribiendo: Bool

    init(_ actual: String, validar: @escaping (String) -> String?, guardar: @escaping (String) -> Void) {
        self.actual = actual; self.validar = validar; self.guardar = guardar
        _nombre = State(initialValue: actual) // desde el primer fotograma, sin parpadeo
    }
    var body: some View {
        TextField("Nombre", text: $nombre).textFieldStyle(.plain).focused($escribiendo).onSubmit(hecho)
            .onChange(of: escribiendo) { _, dentro in if !dentro { hecho() } }
    }
    private func hecho() {
        guard let n = validar(nombre) else { nombre = actual; return }
        if n != actual { guardar(n) }
        nombre = n
    }
}

struct EtiquetasView: View {
    let estado: Estado
    let volver: () -> Void
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        let hayGrupos = !estado.gruposVisibles.isEmpty
        let sueltas = estado.datos.etiquetas.filter { $0.archivada }, grupos = estado.datos.grupos.filter(\.archivado)
        VStack(spacing: 12) {
            HStack {
                Button("Volver", systemImage: "chevron.left", action: volver).labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 28))
                Text("Asignaturas").font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            AltoMaximo(maximo: 420) {
                ScrollView {
                    VStack(spacing: 10) {
                        ForEach(estado.gruposVisibles) { g in
                            VStack(alignment: .leading, spacing: 0) { cabecera(g); filas(g.id) }.tarjeta()
                        }
                        VStack(alignment: .leading, spacing: 0) {
                            if hayGrupos { titulo(String(localized: "Sin grupo")) }
                            filas(nil)
                        }
                        .tarjeta()
                        CampoNuevo(texto: String(localized: "Nuevo grupo (curso, área…)"), validar: { estado.nombreDeGrupoValido($0) }) { n in
                            cambiar { estado.crearGrupo(n) }
                        }
                        .tarjeta()
                        if !sueltas.isEmpty || !grupos.isEmpty {
                            VStack(alignment: .leading, spacing: 0) {
                                titulo(String(localized: "Archivado"))
                                ForEach(grupos) { g in
                                    archivado(g.nombre, Image(systemName: "folder")) { estado.cambiarGrupo(g.id) { $0.archivado = false } }
                                }
                                ForEach(sueltas) { e in
                                    archivado(e.nombre, Image(systemName: "circle.fill")) { estado.cambiarEtiqueta(e.id) { $0.archivada = false } }
                                }
                            }
                            .tarjeta()
                        }
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
    }

    private func titulo(_ t: String) -> some View {
        Text(t).font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary).frame(height: 24)
    }

    private func cabecera(_ g: Grupo) -> some View {
        HStack {
            NombreEditable(g.nombre, validar: { estado.nombreDeGrupoValido($0, salvo: g.id) }) { n in
                estado.cambiarGrupo(g.id) { $0.nombre = n }
            }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
            MenuMas(nombre: g.nombre) {
                Button("Archivar grupo con sus asignaturas") { cambiar { estado.cambiarGrupo(g.id) { $0.archivado = true } } }
                Button("Quitar grupo y dejar sus asignaturas") { cambiar { estado.quitarGrupo(g.id) } }
            }
        }
        .frame(height: 24)
    }

    @ViewBuilder private func filas(_ grupo: UUID?) -> some View {
        ForEach(estado.etiquetas(de: grupo)) { FilaEtiqueta(estado: estado, etiqueta: $0) }
        CampoNuevo(texto: String(localized: "Nueva asignatura"), validar: { estado.nombreValido($0) }) { n in
            cambiar { _ = estado.crearEtiqueta(n, grupo: grupo) }
        }
    }

    private func archivado(_ nombre: String, _ icono: Image, recuperar: @escaping () -> Void) -> some View {
        HStack(spacing: 9) {
            icono.font(.system(size: 10)).frame(width: 12)
            Text(nombre).lineLimit(1)
            Spacer()
            Button("Recuperar") { cambiar(recuperar) }.buttonStyle(.plain).foregroundStyle(Color.accentColor)
        }
        .foregroundStyle(.secondary).frame(height: 30)
    }

    private func cambiar(_ accion: () -> Void) { withAnimation(sinMovimiento ? nil : Estilo.cambio, accion) }
}

/// Qué apps se bloquean. Las marcadas al abrir la lista salen arriba, y no se mueven mientras eliges.
struct AppsView: View {
    let estado: Estado
    let volver: () -> Void
    @State private var busqueda = ""
    @State private var primero: Set<String>?

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Button("Volver", systemImage: "chevron.left", action: volver).labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 28))
                Text("Apps bloqueadas").font(.system(size: 14, weight: .semibold))
                Spacer()
            }
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").font(.system(size: 12)).foregroundStyle(.secondary)
                TextField("Buscar", text: $busqueda).textFieldStyle(.plain)
            }
            .tarjeta(9)
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(visibles) { a in
                        Toggle(isOn: Binding(get: { estado.estaBloqueada(a.id) }, set: { estado.bloquear(a.id, $0) })) {
                            HStack(spacing: 9) {
                                Image(nsImage: NSWorkspace.shared.icon(forFile: a.ruta)).resizable().frame(width: 22, height: 22)
                                Text(a.nombre).lineLimit(1)
                            }
                        }
                        .toggleStyle(Interruptor()).frame(height: 34)
                    }
                }
                .padding(.horizontal, 12).padding(.vertical, 4)
            }
            .frame(height: 340)
            .overlay { if visibles.isEmpty, !estado.apps.isEmpty { Text("Ninguna app con ese nombre").font(.callout).foregroundStyle(.secondary) } }
            .tarjeta(0)
            Text("Al empezar se ocultan, y si intentas usar una, se tapa la pantalla. No se cierran, así que no pierdes nada. En la pausa y al acabar puedes usarlas.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 4)
        }
        .onAppear { estado.buscarApps(); primero = estado.configuracion.bloqueadas.map(Set.init) }
        .onChange(of: estado.configuracion.bloqueadas) { _, b in if primero == nil { primero = b.map(Set.init) } }
    }

    private var visibles: [AppInstalada] {
        let t = busqueda.trimmingCharacters(in: .whitespaces)
        let a = t.isEmpty ? estado.apps : estado.apps.filter { $0.nombre.localizedStandardContains(t) }
        let p = primero ?? []
        return a.filter { p.contains($0.id) } + a.filter { !p.contains($0.id) }
    }
}

/// Los tres puntos con las acciones de una fila.
struct MenuMas<C: View>: View {
    let nombre: String
    @ViewBuilder let opciones: C
    var body: some View {
        Menu { opciones } label: { Image(systemName: "ellipsis").frame(width: 22, height: 22).contentShape(Rectangle()) }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize().foregroundStyle(.secondary)
            .accessibilityLabel("Opciones de \(nombre)")
    }
}

struct FilaEtiqueta: View {
    let estado: Estado
    let etiqueta: Etiqueta
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        HStack(spacing: 9) {
            Menu {
                ForEach(Paleta.nombres, id: \.self) { c in
                    Toggle(Paleta.nombreVisible(c), isOn: Binding(
                        get: { c == etiqueta.color }, set: { _ in estado.cambiarEtiqueta(etiqueta.id) { $0.color = c } }))
                }
            } label: {
                Image(systemName: "circle.fill").foregroundStyle(Paleta.color(etiqueta.color))
            }
            .menuStyle(.button).buttonStyle(.plain).menuIndicator(.hidden).fixedSize()
            .accessibilityLabel("Color de \(etiqueta.nombre)")
            NombreEditable(etiqueta.nombre, validar: { estado.nombreValido($0, salvo: etiqueta.id) }) { n in
                estado.cambiarEtiqueta(etiqueta.id) { $0.nombre = n }
            }
            MenuMas(nombre: etiqueta.nombre) {
                if !estado.gruposVisibles.isEmpty {
                    Menu("Mover a") {
                        ForEach(estado.gruposVisibles) { destino($0.nombre, $0.id) }
                        destino(String(localized: "Sin grupo"), nil)
                    }
                }
                Button("Archivar") { cambiar { $0.archivada = true } }
            }
        }
        .frame(height: 32)
    }

    private func destino(_ nombre: String, _ grupo: UUID?) -> some View {
        Toggle(nombre, isOn: Binding(get: { etiqueta.grupo == grupo }, set: { _ in cambiar { $0.grupo = grupo } }))
    }

    private func cambiar(_ cambio: (inout Etiqueta) -> Void) {
        withAnimation(sinMovimiento ? nil : Estilo.cambio) { estado.cambiarEtiqueta(etiqueta.id, cambio) }
    }
}
