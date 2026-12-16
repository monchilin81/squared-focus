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
        if ProcessInfo.processInfo.environment["SF_SILENCIO"] != nil { Task { await silencio(e, dir) }; return }
        if ProcessInfo.processInfo.environment["SF_LENTO"] != nil { Task { await pelicula(e, c, dir) }; return }
        Task {
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "1-primera-vez")
            e.crearEtiqueta("Biosensores"); e.crearEtiqueta("Procesamiento de imagen"); e.crearEtiqueta("Biomecánica")
            print("repetida rechazada:", !e.crearEtiqueta(" biosensores "))
            await foto(PanelView(estado: e, nav: Navegacion()), dir, "2-inicio")
            await foto(InicioView(estado: e, nav: Navegacion(eligiendo: true)).padding(14), dir, "2b-elegir")
            e.crearGrupo("4º Ingeniería Biomédica"); e.crearGrupo("Idiomas"); let g = e.datos.grupos[0].id
            e.crearEtiqueta("Inglés", grupo: e.datos.grupos[1].id)
            for x in e.datos.etiquetas.prefix(2) { e.cambiarEtiqueta(x.id) { $0.grupo = g } }
            await foto(PanelView(estado: e, nav: Navegacion(editando: true)), dir, "3-asignaturas")
            await foto(InicioView(estado: e, nav: Navegacion(eligiendo: true)).padding(14), dir, "3b-elegir-grupos")
            e.cambiarGrupo(g) { $0.archivado = true }
            print("grupo archivado: quedan", e.etiquetasVisibles.map(\.nombre), "| elegida:", e.etiquetaElegida?.nombre ?? "-")
            e.cambiarGrupo(g) { $0.archivado = false }
            e.configuracion.etiqueta = e.datos.etiquetas[0].id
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
            let anchos = Set((0..<3599).map { Barra(simbolo: "square.inset.filled", texto: Formato.reloj(Double($0)), molde: "00:00").ancho })
            print("anchos distintos del icono en una hora:", anchos.count)
            await foto(VStack(alignment: .leading, spacing: 6) {
                ForEach(["9:59", "11:11", "48:08"], id: \.self) { Image(nsImage: Barra(simbolo: "square.inset.filled", texto: $0, molde: "00:00").imagen) }
                Image(nsImage: Barra(simbolo: "square.inset.filled", texto: "+3:12", molde: "+00:00").imagen)
                Image(nsImage: Barra(simbolo: "pause.fill", texto: "En pausa", molde: "En pausa").imagen)
                Image(nsImage: Barra(simbolo: "square.inset.filled", texto: "¡Completada!", molde: "¡Completada!").imagen)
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
        e.crearGrupo("4º Ingeniería Biomédica"); let g = e.datos.grupos[0].id
        e.crearEtiqueta("Biosensores", grupo: g); e.crearEtiqueta("Procesamiento de imagen", grupo: g); e.crearEtiqueta("Inglés")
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
