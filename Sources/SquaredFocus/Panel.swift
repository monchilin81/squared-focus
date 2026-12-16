import AppKit
import Nucleo
import SwiftUI

/// El icono de la barra y su panel. La ventana es transparente, llega hasta abajo y no cambia nunca de tamaño:
/// lo que crece y encoge es la tarjeta de dentro. Así las animaciones no pelean con la ventana.
@MainActor
final class ControladorPanel {
    static let ancho: CGFloat = 316
    /// Espacio alrededor para la sombra.
    static let margen: CGFloat = 22

    private let estado: Estado
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let visible = Visibilidad()
    private var panel: NSPanel?
    private(set) var nav = Navegacion()
    private var monitores: [Any] = []
    private var cambioDeApp: NSObjectProtocol?
    private var cerradoFuera = Date.distantPast
    /// Alto de la tarjeta, para saber si un clic cae fuera de ella.
    private(set) var altura: CGFloat = 0

    var abierto: Bool { panel != nil && visible.si }
    var marcoPanel: NSRect? { panel?.frame }
    var numeroVentana: Int? { panel?.windowNumber }
    var marcoIcono: NSRect? { item.button?.window?.frame }

    init(estado: Estado) {
        self.estado = estado
        item.autosaveName = "SquaredFocus"
        item.button?.target = self
        item.button?.action = #selector(pulsado)
        item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        pintar()
    }

    /// Redibuja el icono solo cuando cambia algo de lo que enseña.
    private func pintar() {
        let b = withObservationTracking { Barra(estado) } onChange: { [weak self] in
            Task { @MainActor in self?.pintar() }
        }
        item.button?.image = b.imagen
        item.button?.setAccessibilityLabel("Squared Focus \(b.texto)")
    }

    @objc private func pulsado() {
        let e = NSApp.currentEvent
        clicIcono(derecho: e?.type == .rightMouseDown || e?.modifierFlags.contains(.control) == true
                  || NSEvent.pressedMouseButtons & 2 != 0)
    }

    /// Clic normal: abre o cierra el panel. Con dos dedos y una sesión en marcha: pausa o sigue, sin abrir nada.
    func clicIcono(derecho: Bool) {
        guard derecho, let s = estado.activa else { return alternar() }
        s.enPausa || s.suspendida ? estado.reanudar() : estado.pausar()
    }

    func alternar() {
        // macOS puede contar el clic en el icono también como un clic fuera: sin esto, se cerraría y se volvería a abrir.
        if abierto { cerrar() } else if Date().timeIntervalSince(cerradoFuera) > 0.4 { abrir() }
    }

    func clicFuera(en punto: NSPoint = NSEvent.mouseLocation) {
        if let icono = marcoIcono, icono.insetBy(dx: 0, dy: -6).contains(punto) { return } // lo atiende `alternar`
        cerradoFuera = Date()
        cerrar()
    }

    func abrir() {
        quitarVigilancia()
        panel?.orderOut(nil)
        estado.refrescar()
        estado.comprobarAtajo()
        nav = Navegacion()
        let p = PanelConTeclado(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel],
                                backing: .buffered, defer: false)
        p.isOpaque = false; p.backgroundColor = .clear; p.hasShadow = false
        p.level = .popUpMenu; p.isReleasedWhenClosed = false; p.animationBehavior = .none
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        p.alCancelar = { [weak self] in self?.cerrar() }
        let vista = NSHostingView(rootView: MarcoPanel(estado: estado, nav: nav, visible: visible) { [weak self] in self?.altura = $0 })
        vista.sizingOptions = []
        p.contentView = vista
        panel = p
        colocar()
        p.makeKeyAndOrderFront(nil)
        item.button?.highlight(true)
        visible.si = true
        let botones: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown]
        let fuera = NSEvent.addGlobalMonitorForEvents(matching: botones) { [weak self] _ in
            MainActor.assumeIsolated { self?.clicFuera() }
        }
        // Por si macOS entrega a la ventana un clic en su zona transparente.
        let dentro = NSEvent.addLocalMonitorForEvents(matching: botones) { [weak self] e in
            MainActor.assumeIsolated {
                guard let self, let v = e.window, v === self.panel else { return }
                let punto = v.convertPoint(toScreen: e.locationInWindow)
                if !self.marcoTarjeta.contains(punto) { self.clicFuera(en: punto) }
            }
            return e
        }
        monitores = [fuera, dentro].compactMap { $0 }
        cambioDeApp = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.cerrar() }
            }
    }

    func cerrar() {
        guard let p = panel, visible.si else { return }
        visible.si = false
        item.button?.highlight(false)
        quitarVigilancia()
        Task {
            try? await Task.sleep(for: .seconds(0.16))
            p.orderOut(nil)
            if panel === p, !visible.si { panel = nil }
        }
    }

    func quitarVigilancia() {
        monitores.forEach(NSEvent.removeMonitor)
        if let o = cambioDeApp { NSWorkspace.shared.notificationCenter.removeObserver(o) }
        monitores = []; cambioDeApp = nil
    }

    var marcoTarjeta: NSRect {
        guard let p = panel?.frame else { return .zero }
        return NSRect(x: p.minX + Self.margen, y: p.maxY - Self.margen - altura, width: Self.ancho, height: altura)
    }

    /// Solo al abrir: aunque el icono se ensanche con el tiempo, el panel abierto no se mueve.
    private func colocar() {
        guard let p = panel, let icono = marcoIcono else { return }
        let zona = (item.button?.window?.screen ?? NSScreen.main)?.visibleFrame ?? .zero
        let m = Self.margen
        let x = min(max(icono.midX - Self.ancho / 2, zona.minX + 8), zona.maxX - Self.ancho - 8)
        // Recién arrancada, macOS aún no ha colocado el icono: se usa el borde de la barra.
        let arriba = (icono.minY > zona.midY ? icono.minY : zona.maxY) - 6 + m
        p.setFrame(NSRect(x: x - m, y: zona.minY, width: Self.ancho + 2 * m, height: arriba - zona.minY), display: true)
    }
}

@MainActor @Observable
final class Visibilidad { var si = false }

/// Admite escribir en sus campos sin quitarle el foco a la app en la que estabas.
final class PanelConTeclado: NSPanel {
    var alCancelar: () -> Void = {}
    override var canBecomeKey: Bool { true }
    override func cancelOperation(_ sender: Any?) { alCancelar() }
}

/// Fondo redondeado, sombra y entrada del panel.
struct MarcoPanel: View {
    let estado: Estado
    let nav: Navegacion
    let visible: Visibilidad
    let medir: (CGFloat) -> Void
    @State private var dentro = false
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    var body: some View {
        PanelView(estado: estado, nav: nav)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { medir($0) }
            .shadow(color: .black.opacity(0.22), radius: 12, y: 5)
            .scaleEffect(dentro || sinMovimiento ? 1 : 0.94, anchor: .top)
            .opacity(dentro ? 1 : 0)
            .padding(ControladorPanel.margen)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .onAppear { withAnimation(.smooth(duration: 0.24)) { dentro = true } }
            .onChange(of: visible.si) { _, si in withAnimation(.easeOut(duration: 0.14)) { dentro = si } }
    }
}

extension View {
    /// Casi opaco: se intuye lo de detrás, pero no tiñe el panel ni estorba para leer.
    func fondoPanel() -> some View {
        let forma = RoundedRectangle(cornerRadius: 24, style: .continuous)
        return background {
            ZStack {
                forma.fill(.thickMaterial)
                forma.fill(Color(nsColor: .windowBackgroundColor).opacity(0.75))
            }
        }
        .clipShape(forma)
        .overlay { forma.strokeBorder(.primary.opacity(0.1)) }
    }
}
