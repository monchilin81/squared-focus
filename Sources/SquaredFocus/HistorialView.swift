import Nucleo
import SwiftUI

/// Tiempo de hoy, de la semana y total, lo de cada asignatura y la lista de sesiones para corregirlas o borrarlas.
struct HistorialView: View {
    let estado: Estado
    let volver: () -> Void
    @State private var borrando: UUID?
    @Environment(\.accessibilityReduceMotion) private var sinMovimiento

    /// El idioma en que se ve la app (español o inglés), no solo el formato regional del Mac.
    private static let idioma = Locale(identifier: Bundle.main.preferredLocalizations.first ?? "es")

    var body: some View {
        let sesiones = estado.sesionesTerminadas
        VStack(spacing: 12) {
            HStack {
                Button("Volver", systemImage: "chevron.left", action: volver).labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 28))
                Text("Historial").font(.system(size: 14, weight: .semibold))
                Spacer()
                Button("Exportar", systemImage: "square.and.arrow.up") { estado.exportar() }
                    .labelStyle(.iconOnly).buttonStyle(BotonRedondo(lado: 28)).disabled(sesiones.isEmpty)
                    .help("Exportar en CSV, en el formato de apps de concentración como Forest")
            }
            HStack(spacing: 0) {
                cifra(String(localized: "Hoy"), estado.sumadoHoy)
                Divider().frame(height: 30)
                cifra(String(localized: "Esta semana"), estado.sumadoSemana)
                Divider().frame(height: 30)
                cifra(String(localized: "Total"), Historial.total(sesiones))
            }
            .tarjeta(10)
            if sesiones.isEmpty {
                Text("Aquí verás tus sesiones cuando acabes la primera.").font(.callout).foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity).tarjeta()
            } else {
                AltoMaximo(maximo: 420) {
                    ScrollView {
                        VStack(spacing: 12) {
                            asignaturas(sesiones)
                            lista(sesiones)
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                }
            }
        }
    }

    private func cifra(_ titulo: String, _ t: TimeInterval) -> some View {
        VStack(spacing: 2) {
            Text(Formato.duracion(t)).font(.system(size: 15, weight: .semibold)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
            Text(titulo).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private func titulo(_ t: String) -> some View {
        Text(t).font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func asignaturas(_ sesiones: [Sesion]) -> some View {
        let filas = Historial.porEtiqueta(sesiones)
        let maximo = filas.first?.tiempo ?? 1
        return VStack(spacing: 7) {
            titulo(String(localized: "Por asignatura"))
            ForEach(filas, id: \.etiqueta) { f in
                let color = Paleta.color(estado.etiqueta(f.etiqueta)?.color ?? "gris")
                VStack(spacing: 4) {
                    HStack {
                        Text(estado.nombre(f.etiqueta)).lineLimit(1)
                        Spacer()
                        Text(Formato.duracion(f.tiempo)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    .font(.callout)
                    GeometryReader { g in
                        Capsule().fill(color.gradient).frame(width: max(4, g.size.width * f.tiempo / maximo))
                    }
                    .frame(height: 4)
                }
            }
        }
        .tarjeta()
    }

    private func lista(_ sesiones: [Sesion]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Historial.porDia(sesiones), id: \.dia) { d in
                titulo(nombreDelDia(d.dia)).padding(.top, 6).padding(.bottom, 2)
                ForEach(d.sesiones) { fila($0) }
            }
        }
        .tarjeta()
    }

    private func nombreDelDia(_ d: Date) -> String {
        let cal = Historial.calendario
        if cal.isDateInToday(d) { return String(localized: "Hoy") }
        if cal.isDateInYesterday(d) { return String(localized: "Ayer") }
        let mismoAño = cal.isDate(d, equalTo: Date(), toGranularity: .year)
        let f = mismoAño ? Date.FormatStyle(locale: Self.idioma).weekday(.wide).day().month(.wide)
                         : Date.FormatStyle(locale: Self.idioma).weekday(.wide).day().month(.wide).year()
        return d.formatted(f).capitalized(with: Self.idioma)
    }

    @ViewBuilder private func fila(_ s: Sesion) -> some View {
        HStack(spacing: 9) {
            Circle().fill(Paleta.color(estado.etiqueta(s.etiqueta)?.color ?? "gris").gradient).frame(width: 10, height: 10)
            VStack(alignment: .leading, spacing: 1) {
                Text(estado.nombre(s.etiqueta)).lineLimit(1)
                Text(detalle(s)).font(.caption).foregroundStyle(s.resultado == .cancelada ? Color.red.opacity(0.85) : .secondary).lineLimit(1)
            }
            Spacer(minLength: 4)
            if borrando == s.id {
                Button("Borrar") { cambiar { estado.borrarSesion(s.id); borrando = nil } }
                    .buttonStyle(.plain).foregroundStyle(.red).font(.callout.weight(.semibold))
                Button("No") { cambiar { borrando = nil } }.buttonStyle(.plain).foregroundStyle(.secondary).font(.callout)
            } else {
                Text(Formato.duracion(Historial.total(s))).monospacedDigit().foregroundStyle(.secondary).font(.callout)
                MenuMas(nombre: String(localized: "la sesión")) {
                    Menu("Cambiar asignatura") {
                        ForEach(estado.etiquetasVisibles) { e in
                            Toggle(e.nombre, isOn: Binding(get: { s.etiqueta == e.id },
                                                           set: { _ in estado.cambiarAsignatura(deSesion: s.id, a: e.id) }))
                        }
                    }
                    Button("Borrar…") { cambiar { borrando = s.id } }
                }
            }
        }
        .frame(minHeight: 38)
    }

    private func detalle(_ s: Sesion) -> String {
        let hora = Date.FormatStyle(locale: Self.idioma).hour(.twoDigits(amPM: .omitted)).minute()
        let horas = "\(s.inicio.formatted(hora))–\((s.fin ?? s.inicio).formatted(hora))"
        // Lo normal es completarla: solo se dice cuando no.
        let resultado: String? = switch s.resultado {
        case .completada: nil
        case .paradaAntes: String(localized: "Parada antes")
        case .cancelada: String(localized: "Cancelada")
        case nil: String(localized: "En curso")
        }
        let pausas = s.tramos.count { $0.tipo == .pausa }
        return [horas, resultado, pausas == 0 ? nil : pausas == 1 ? String(localized: "1 pausa") : String(localized: "\(pausas) pausas")]
            .compactMap { $0 }.joined(separator: " · ")
    }

    private func cambiar(_ accion: () -> Void) { withAnimation(sinMovimiento ? nil : Estilo.cambio, accion) }
}
