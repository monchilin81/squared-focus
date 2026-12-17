#if DEBUG
import AppKit
import Nucleo
import SwiftUI

/// Solo en compilaciones de prueba: recorre la app y guarda imágenes de sus propias pantallas.
/// No captura nada del resto del Mac. Uso: SF_DATOS=… SF_VELOCIDAD=60 SF_ENSAYO=carpeta SquaredFocus
@MainActor
enum Ensayo {
    static func lanzar(_ e: Estado, _ c: ControladorPanel) {
        guard let ruta = ProcessInfo.processInfo.environment["SF_ENSAYO"] else { return }
        let dir = URL(fileURLWithPath: ruta, isDirectory: true)
        // Solo exporta el historial de SF_DATOS a historial.csv y sale.
        if ProcessInfo.processInfo.environment["SF_EXPORTAR"] != nil {
            try? Historial.csv(e.datos.sesiones, nombre: e.nombre).write(to: dir.appendingPathComponent("historial.csv"), atomically: true, encoding: .utf8)
            NSApp.terminate(nil); return
        }
        if ProcessInfo.processInfo.environment["SF_SILENCIO"] != nil { Task { await silencio(e, dir) }; return }
        if ProcessInfo.processInfo.environment["SF_BLOQUEO"] != nil { Task { await bloqueo(e, dir) }; return }
        if ProcessInfo.processInfo.environment["SF_LENTO"] != nil { Task { await pelicula(e, c, dir) }; return }
        Task {
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "1-primera-vez")
            e.crearEtiqueta(demo("Biosensores", "Biosensors")); e.crearEtiqueta(demo("Procesamiento de imagen", "Image Processing")); e.crearEtiqueta(demo("Biomecánica", "Biomechanics"))
            print("repetida rechazada:", !e.crearEtiqueta(demo(" biosensores ", " biosensors ")))
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "2-inicio")
            await foto(InicioView(estado: e, nav: Navegacion(eligiendo: true)).padding(14), dir, "2b-elegir")
            e.crearGrupo(demo("4º Ingeniería Biomédica", "Year 4 Biomedical Eng.")); e.crearGrupo(demo("Idiomas", "Languages")); let g = e.datos.grupos[0].id
            e.crearEtiqueta(demo("Inglés", "English"), grupo: e.datos.grupos[1].id)
            for x in e.datos.etiquetas.prefix(2) { e.cambiarEtiqueta(x.id) { $0.grupo = g } }
            await foto(PanelView(estado: e, nav: Navegacion(editando: true)), dir, "3-asignaturas")
            await foto(InicioView(estado: e, nav: Navegacion(eligiendo: true)).padding(14), dir, "3b-elegir-grupos")
            e.cambiarGrupo(g) { $0.archivado = true }
            print("grupo archivado: quedan", e.etiquetasVisibles.map(\.nombre), "| elegida:", e.etiquetaElegida?.nombre ?? "-")
            e.cambiarGrupo(g) { $0.archivado = false }
            e.configuracion.etiqueta = e.datos.etiquetas[0].id
            _ = e.activarBloqueo(true); await espera(1.5)
            print("apps:", e.apps.count, "| marcadas:", e.apps.filter { e.estaBloqueada($0.id) }.map(\.nombre))
            await foto(PanelView(estado: e, nav: Navegacion(apps: true)), dir, "3c-apps")
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "3d-inicio-bloqueo")
            // La ventana de verdad: pegada a la barra y sin hueco al pasar de alta a baja.
            c.abrir(); await espera(0.6); hueco(c, "temporizador")
            e.configuracion.modo = .cronometro; await espera(0.9); hueco(c, "cronómetro")
            e.configuracion.modo = .temporizador; await espera(0.9); hueco(c, "temporizador")
            if let n = c.numeroVentana { // captura solo la ventana de la app, no el resto de la pantalla
                let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                p.arguments = ["-x", "-l\(n)", dir.appendingPathComponent("real.png").path]
                try? p.run(); await espera(1.5)
            }
            c.cerrar(); await espera(0.4); print("cerrado:", !c.abierto, c.marcoPanel == nil)
            c.alternar(); await espera(0.5); let a1 = c.abierto
            if let i = c.marcoIcono { c.clicFuera(en: NSPoint(x: i.midX, y: i.midY)) } // el mismo clic, visto como «fuera»
            c.alternar(); print("icono: abre", a1, "| segundo clic cierra", !c.abierto); await espera(0.5)
            c.clicIcono(derecho: true); await espera(0.5); print("dos dedos sin sesión abre el panel:", c.abierto); c.clicFuera(en: .zero); c.alternar()
            print("si macOS lo da como clic fuera, no se reabre:", !c.abierto); await espera(0.6)
            e.configuracion.minutos = 25; e.configuracion.silencio = true; await espera(0.3)
            e.empezar()
            await espera(3)
            print("silencio de mentira en sesión:", e.silencio.situacion)
            await cristal(e, dir)
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "4-sesion")
            if let s = e.activa { await foto(SesionView(estado: e, sesion: s, confirmando: true).padding(14), dir, "5-cancelar") }
            NSApp.terminate(nil); await espera(0.2)
            print("salir con sesión: sigue abierta, aviso =", e.aviso ?? "ninguno", "| barra:", Barra(e).texto)
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "5b-salir"); e.quitarAviso()
            c.clicIcono(derecho: true); let p1 = e.activa?.enPausa == true, m1 = e.mensaje ?? "ninguno"
            c.clicIcono(derecho: true); print("dos dedos: pausa", p1, "| mensaje", m1, "| otra vez sigue", e.activa?.enPausa == false, "| mensaje", e.mensaje ?? "ninguno")
            e.pausar(); await espera(1)
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "6-pausa")
            print("mensaje al pausar:", e.mensaje ?? "ninguno")
            await espera(3.2); print("a 1 min del final de la pausa, mensaje:", e.mensaje ?? "ninguno")
            await espera(2) // la pausa acaba sola a los 5 minutos (5 s reales)
            print("sigue sola tras la pausa:", e.activa?.enPausa == false, "| barra:", Barra(e).texto)
            e.suspender(); print("tapa cerrada:", e.activa?.suspendida == true)
            await espera(5); print("al volver sigue:", e.activa?.suspendida == false, "| mensaje:", e.mensaje ?? "ninguno")
            while e.activa != nil { await espera(0.2) }
            print("el temporizador acaba solo | barra:", Barra(e).texto, "| dura", Formato.duracion(e.porValorar?.concentrado(hasta: e.ahora) ?? 0))
            await espera(6.5); print("mensaje 6 s después:", e.mensaje ?? "ninguno")
            e.configuracion.seguir = true; e.empezar()
            while e.activa?.extra(e.ahora) == nil { await espera(0.2) }
            print("con «seguir»: en curso =", e.activa != nil, "| barra:", Barra(e).texto)
            await espera(7); print("barra con extra:", Barra(e).texto)
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "7-extra")
            e.configuracion.seguir = false
            e.finalizar(); print("resultado:", e.datos.sesiones.last?.resultado?.rawValue ?? "-")
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "8-valorar")
            e.valorar(4); print("valoración guardada:", e.datos.sesiones.last?.valoracion ?? 0, "| pregunta fuera:", e.porValorar == nil)
            e.configuracion.modo = .cronometro; e.empezar(); await espera(2); e.finalizar()
            print("corta:", e.datos.sesiones.last?.resultado?.rawValue ?? "-", "| hoy suma:", Formato.duracion(e.sumadoHoy))
            // Historial: corregir, exportar y borrar.
            e.crearEtiqueta(demo("Matemáticas", "Maths"))
            if let ult = e.datos.sesiones.last, let m = e.datos.etiquetas.first(where: { $0.nombre == demo("Matemáticas", "Maths") }) {
                e.cambiarAsignatura(deSesion: ult.id, a: m.id)
                print("historial: cambiada a", e.nombre(e.datos.sesiones.last!.etiqueta))
            }
            await foto(PanelView(estado: e, nav: Navegacion(historial: true)), dir, "10-historial")
            try? Historial.csv(e.datos.sesiones, nombre: e.nombre).write(to: dir.appendingPathComponent("historial.csv"), atomically: true, encoding: .utf8)
            let n = e.datos.sesiones.count
            if let ult = e.datos.sesiones.last { e.borrarSesion(ult.id) }
            print("historial: borrada", n, "→", e.datos.sesiones.count, "| hoy:", Formato.duracion(e.sumadoHoy), "| semana:", Formato.duracion(e.sumadoSemana))
            await foto(PanelView(estado: e, nav: Navegacion(ajustes: true)), dir, "11-ajustes")
            let anchos = Set((0..<3599).map { Barra(simbolo: "", texto: Formato.reloj(Double($0)), molde: "00:00").ancho })
            print("anchos distintos del icono en una hora:", anchos.count)
            await foto(VStack(alignment: .leading, spacing: 6) {
                ForEach(["9:59", "11:11", "48:08"], id: \.self) { Image(nsImage: Barra(simbolo: "", texto: $0, molde: "00:00").imagen) }
                Image(nsImage: Barra(simbolo: "", texto: "+3:12", molde: "+00:00").imagen)
                Image(nsImage: Barra(simbolo: "pause.fill", texto: "En pausa", molde: "En pausa").imagen)
                Image(nsImage: Barra(simbolo: "", texto: "¡Completada!", molde: "¡Completada!").imagen)
            }.padding(16), dir, "9-barra")
            if ProcessInfo.processInfo.environment["SF_MATAR"] != nil { e.empezar(); await espera(3); print("cierre brusco"); fflush(stdout); kill(getpid(), SIGKILL) }
            NSApp.terminate(nil)
        }
    }
    static func hueco(_ c: ControladorPanel, _ que: String) {
        guard let p = c.marcoPanel, let i = c.marcoIcono else { return print("sin panel") }
        let t = c.marcoTarjeta
        func recibe(_ y: CGFloat) -> Bool { NSWindow.windowNumber(at: NSPoint(x: t.midX, y: y), belowWindowWithWindowNumber: 0) == c.numeroVentana }
        print("\(que): separación con la barra \(i.minY - t.maxY), alto \(t.height), ventana \(p.height) | recibe clics dentro \(recibe(t.midY)), debajo \(recibe(t.minY - 60))")
    }
    /// Oculta, abre y (una vez) cierra de verdad la app de SF_BLOQUEO (la pantalla de aviso sale de verdad unos segundos).
    static func bloqueo(_ e: Estado, _ dir: URL) async {
        let id = ProcessInfo.processInfo.environment["SF_BLOQUEO"] ?? "", t0 = Date()
        var lineas: [String] = []
        func apunta(_ s: String) {
            lineas.append(String(format: "%5.1f  ", Date().timeIntervalSince(t0)) + s); print(lineas.last!)
            try? lineas.joined(separator: "\n").write(to: dir.appendingPathComponent("bloqueo.txt"), atomically: true, encoding: .utf8)
        }
        func abiertas() -> [NSRunningApplication] { NSRunningApplication.runningApplications(withBundleIdentifier: id) }
        func abrir() {
            guard let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return }
            NSWorkspace.shared.openApplication(at: u, configuration: .init()) { _, _ in }
        }
        func hasta(_ s: Double, _ c: () -> Bool) async -> Double? {
            let t = Date()
            while Date().timeIntervalSince(t) < s { if c() { return Date().timeIntervalSince(t) }; await espera(0.02) }
            return nil
        }
        func seg(_ d: Double?) -> String { d.map { String(format: "%.2f s", $0) } ?? "NO" }
        e.crearEtiqueta("Prueba"); e.configuracion.modo = .cronometro
        _ = e.activarBloqueo(true); await espera(1.5)
        apunta("apps en la lista: \(e.apps.count), marcadas de entrada: \(e.apps.filter { e.estaBloqueada($0.id) }.map(\.nombre))")
        if abiertas().isEmpty { abrir(); await espera(4) }
        let delante = { NSWorkspace.shared.frontmostApplication?.localizedName ?? "-" }
        func oculta() -> Bool { abiertas().allSatisfy(\.isHidden) }
        func activar() { abiertas().first?.activate(); if abiertas().isEmpty { abrir() } }
        apunta("antes: abierta \(!abiertas().isEmpty), oculta \(oculta()), delante \(delante())")
        e.empezar()
        apunta("al empezar se oculta en \(seg(await hasta(5) { oculta() })), sigue abierta \(!abiertas().isEmpty), aviso \(e.bloqueo.aviso != nil)")
        // Lo que falló el 17: usarla justo después de empezar.
        activar()
        apunta("justo después de empezar: aviso en \(seg(await hasta(3) { e.bloqueo.aviso != nil })), oculta en \(seg(await hasta(3) { oculta() }))")
        e.bloqueo.volver(); await espera(0.6)
        for n in 1...3 {
            let antes = delante()
            if n == 3 { abiertas().forEach { $0.terminate() }; _ = await hasta(8) { abiertas().isEmpty } }
            if n == 1 { activar() } else { abrir() }
            let como = ["con activar", "abriéndola desde el Dock", "abriéndola estando cerrada"][n - 1]
            apunta("intento \(n), \(como): aviso en \(seg(await hasta(5) { e.bloqueo.aviso != nil }))")
            await espera(1.5)
            apunta("   oculta \(oculta()), sigue abierta \(!abiertas().isEmpty), delante \(delante()), aviso sigue \(e.bloqueo.aviso != nil)")
            let teclado = NSApp.windows.contains { $0.level == .screenSaver && $0.isKeyWindow }
            if n == 1 { e.bloqueo.volver() } else { NSApp.windows.first { $0.level == .screenSaver }?.cancelOperation(nil) }
            await espera(0.6)
            apunta("   teclado en el aviso \(teclado) | al volver: aviso \(e.bloqueo.aviso != nil), ventanas \(NSApp.windows.count { $0.level == .screenSaver && $0.isVisible }), delante \(delante()) (antes \(antes))")
        }
        e.pausar(); activar(); await espera(2)
        apunta("en pausa: delante \(delante()), oculta \(oculta()), aviso \(e.bloqueo.aviso != nil)")
        e.reanudar()
        apunta("al seguir se oculta en \(seg(await hasta(5) { oculta() })), sigue abierta \(!abiertas().isEmpty)")
        activar(); _ = await hasta(5) { e.bloqueo.aviso != nil }; await espera(0.5)
        let puesto = e.bloqueo.aviso != nil
        e.finalizar(); await espera(0.3)
        apunta("si acaba con el aviso puesto (\(puesto)): queda \(e.bloqueo.aviso != nil), ventanas \(NSApp.windows.count { $0.level == .screenSaver && $0.isVisible })")
        apunta("intentos guardados: \(e.datos.sesiones.last?.intentos.count ?? -1), con bloqueo \(e.datos.sesiones.last?.bloqueo == true)")
        await espera(1); activar(); await espera(2)
        apunta("al acabar se puede usar: delante \(delante()), oculta \(oculta()), aviso \(e.bloqueo.aviso != nil)")
        NSApp.terminate(nil)
    }

    /// Con el No molestar de este Mac. Pregunta a macOS por separado qué modo hay en cada momento.
    static func silencio(_ e: Estado, _ dir: URL) async {
        var lineas: [String] = []
        func apunta(_ que: String) async {
            lineas.append("\(que): app = \(e.silencio.situacion), macOS = «\(await Atajo.ejecutar("estado") ?? "sin respuesta")»")
            try? lineas.joined(separator: "\n").write(to: dir.appendingPathComponent("silencio.txt"), atomically: true, encoding: .utf8)
        }
        e.crearEtiqueta("Prueba"); e.configuracion.modo = .cronometro; e.configuracion.silencio = true
        await espera(2); lineas.append("atajo listo: \(e.atajoListo.map(String.init) ?? "sin saber")")
        await apunta("antes")
        e.empezar(); await espera(3); await apunta("en sesión")
        e.pausar(); await espera(3); await apunta("en pausa")
        e.reanudar(); await espera(3); await apunta("al seguir")
        if ProcessInfo.processInfo.environment["SF_MATAR"] != nil { kill(getpid(), SIGKILL) }
        // Al cerrar justo después, tiene que quitarlo antes de irse. Con SF_APAGAR, como si se apagara el Mac con la sesión en marcha.
        if ProcessInfo.processInfo.environment["SF_APAGAR"] == nil { e.finalizar() }
        RunLoop.main.add(Timer(timeInterval: 0.1, repeats: false) { _ in MainActor.assumeIsolated { NSApp.terminate(nil) } }, forMode: .common)
    }

    /// Graba cada transición a cámara lenta, capturando solo nuestra ventana.
    static func pelicula(_ e: Estado, _ c: ControladorPanel, _ dir: URL) async {
        e.crearGrupo(demo("4º Ingeniería Biomédica", "Year 4 Biomedical Eng.")); let g = e.datos.grupos[0].id
        e.crearEtiqueta(demo("Biosensores", "Biosensors"), grupo: g); e.crearEtiqueta(demo("Procesamiento de imagen", "Image Processing"), grupo: g); e.crearEtiqueta(demo("Inglés", "English"))
        await espera(1.5) // al arrancar, macOS tarda un momento en colocar el icono
        c.abrir(); c.quitarVigilancia() // si no, se cerraría al usar el Mac mientras graba
        await espera(3)
        func escena(_ nombre: String, _ accion: () async -> Void) async {
            await accion()
            let t0 = Date()
            for i in 0..<9 {
                let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
                p.arguments = ["-x", "-o", "-l\(c.numeroVentana ?? 0)", dir.appendingPathComponent("\(nombre)-\(i).png").path]
                try? p.run()
                while p.isRunning { await espera(0.02) }
                let falta = Double(i + 1) * 0.45 - Date().timeIntervalSince(t0)
                if falta > 0 { await espera(falta) }
            }
            print(nombre, "alto final", c.altura, c.abierto ? "" : "CERRADO")
        }
        await escena("a-a-cronometro") { withAnimation(Estilo.cambio) { e.configuracion.modo = .cronometro } }
        await escena("b-a-temporizador") { withAnimation(Estilo.cambio) { e.configuracion.modo = .temporizador } }
        await escena("c-desplegar") { withAnimation(Estilo.cambio) { c.nav.eligiendo.toggle() } }
        await escena("d-plegar") { withAnimation(Estilo.cambio) { c.nav.eligiendo.toggle() } }
        withAnimation(Estilo.cambio) { c.nav.eligiendo.toggle() }; await espera(4)
        await escena("e-editar") { withAnimation(Estilo.cambio) { c.nav.editando = true; c.nav.eligiendo = false } }
        await escena("f-volver") { c.nav.editando = false }
        withAnimation(Estilo.cambio) { e.configuracion.modo = .cronometro }; await espera(4)
        await escena("g-empezar") { e.empezar() }
        await escena("h-pausar") { withAnimation(Estilo.cambio) { e.pausar() } }
        await escena("i-seguir") { withAnimation(Estilo.cambio) { e.reanudar() } }
        e.finalizar(); NSApp.terminate(nil)
    }
    /// La pantalla de aviso, pequeña y sobre una ventana nuestra con letras grandes: así se ve si se distingue lo de detrás.
    static func cristal(_ e: Estado, _ dir: URL) async {
        guard let z = NSScreen.main?.visibleFrame else { return }
        let marco = NSRect(x: z.midX - 450, y: z.midY - 300, width: 900, height: 600)
        for oscuro in [false, true] {
            let fondo = NSWindow(contentRect: marco, styleMask: .borderless, backing: .buffered, defer: false)
            fondo.isReleasedWhenClosed = false; fondo.level = .screenSaver
            fondo.contentView = NSHostingView(rootView: ZStack {
                Color.white
                VStack(alignment: .leading) { ForEach(0..<9) { i in
                    Text("Mensaje \(i) de prueba: ¿quedamos a las ocho?").font(.system(size: 34, weight: .bold)).foregroundStyle(i % 2 == 0 ? .black : .green)
                } }
            })
            let p = PantallaAviso(estado: e).ventana(marco)
            p.appearance = NSAppearance(named: oscuro ? .darkAqua : .aqua)
            fondo.orderFrontRegardless(); p.orderFrontRegardless(); await espera(0.7)
            let alto = NSScreen.screens[0].frame.maxY
            let c = Process(); c.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture")
            c.arguments = ["-x", "-R\(Int(marco.minX)),\(Int(alto - marco.maxY)),900,600", dir.appendingPathComponent("cristal-\(oscuro ? "oscuro" : "claro").png").path]
            try? c.run(); await espera(1)
            p.orderOut(nil); fondo.orderOut(nil)
        }
    }
    static func espera(_ s: Double) async { try? await Task.sleep(for: .seconds(s)) }

    static func foto(_ v: some View, _ dir: URL, _ nombre: String) async {
        for oscuro in [false, true] {
            let h = NSHostingView(rootView: v.frame(width: ControladorPanel.ancho).fondoPanel())
            h.appearance = NSAppearance(named: oscuro ? .darkAqua : .aqua)
            h.frame.size = h.fittingSize
            let w = NSWindow(contentRect: NSRect(origin: NSPoint(x: -5000, y: -5000), size: h.frame.size),
                             styleMask: .borderless, backing: .buffered, defer: false)
            w.isReleasedWhenClosed = false
            w.contentView = h; w.orderFrontRegardless()
            await espera(0.3)
            guard let r = h.bitmapImageRepForCachingDisplay(in: h.bounds) else { continue }
            h.cacheDisplay(in: h.bounds, to: r)
            try? r.representation(using: .png, properties: [:])?
                .write(to: dir.appendingPathComponent("\(nombre)-\(oscuro ? "oscuro" : "claro").png"))
            w.close()
        }
    }
}
#endif

/// Nombres de ejemplo del ensayo en el idioma en que se ejecuta (para las capturas en inglés).
private func demo(_ es: String, _ en: String) -> String { Bundle.main.preferredLocalizations.first == "en" ? en : es }
