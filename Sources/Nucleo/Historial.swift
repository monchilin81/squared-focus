import Foundation

/// Cuentas del historial y exportación. Sin interfaz, para poder probarlo.
public enum Historial {
    /// Semana de lunes a domingo, como en España.
    public static var calendario: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2; c.minimumDaysInFirstWeek = 4; c.timeZone = .current
        return c
    }

    public static func dia(_ fecha: Date, _ cal: Calendar = calendario) -> DateInterval {
        cal.dateInterval(of: .day, for: fecha) ?? DateInterval(start: fecha, duration: 86_400)
    }

    public static func semana(_ fecha: Date, _ cal: Calendar = calendario) -> DateInterval {
        cal.dateInterval(of: .weekOfYear, for: fecha) ?? DateInterval(start: fecha, duration: 7 * 86_400)
    }

    /// Tiempo de concentración dentro de un intervalo. Lo que pasa de medianoche cuenta en cada día lo suyo.
    public static func sumado(_ sesiones: [Sesion], en intervalo: DateInterval) -> TimeInterval {
        sesiones.reduce(0) { $0 + $1.sumado(en: intervalo) }
    }

    /// Tiempo de concentración de una sesión terminada.
    public static func total(_ s: Sesion) -> TimeInterval { s.fin.map(s.concentrado(hasta:)) ?? 0 }

    public static func total(_ sesiones: [Sesion]) -> TimeInterval { sesiones.reduce(0) { $0 + total($1) } }

    /// Total de cada asignatura, de más a menos. Solo las que tienen algo.
    public static func porEtiqueta(_ sesiones: [Sesion]) -> [(etiqueta: UUID, tiempo: TimeInterval)] {
        Dictionary(grouping: sesiones.filter { !$0.enCurso }, by: \.etiqueta)
            .map { (etiqueta: $0.key, tiempo: total($0.value)) }
            .filter { $0.tiempo > 0 }
            .sorted { $0.tiempo > $1.tiempo }
    }

    /// Sesiones terminadas agrupadas por el día en que empezaron, de la más reciente a la más antigua.
    public static func porDia(_ sesiones: [Sesion], _ cal: Calendar = calendario) -> [(dia: Date, sesiones: [Sesion])] {
        Dictionary(grouping: sesiones.filter { !$0.enCurso }) { cal.startOfDay(for: $0.inicio) }
            .map { (dia: $0.key, sesiones: $0.value.sorted { $0.inicio > $1.inicio }) }
            .sorted { $0.dia > $1.dia }
    }

    // MARK: Exportar

    public static let cabeceraCSV = "Start Time,End Time,Tag,Note,Tree Type,Is Success"

    /// CSV con las columnas de Forest. Cada rato de concentración va en su propia fila, así las pausas
    /// no cuentan como estudio. Si una sesión tiene pausas, la nota dice qué parte es («parte 1 de 2»).
    /// Fechas en ISO 8601 con su desfase horario («2026-12-17T10:33:28+01:00»), en la zona en que se hicieron.
    public static func csv(_ sesiones: [Sesion], nombre: (UUID) -> String) -> String {
        var filas: [(Date, String)] = []
        for s in sesiones where !s.enCurso {
            // Los ratos de menos de un segundo (pausar y seguir de golpe) no se exportan.
            let ratos = s.tramos.filter { $0.tipo == .concentracion && ($0.fin ?? $0.inicio).timeIntervalSince($0.inicio) >= 1 }
            for (i, t) in ratos.enumerated() {
                guard let fin = t.fin else { continue }
                let nota = [s.nota, ratos.count > 1 ? String(localized: "parte \(i + 1) de \(ratos.count)") : nil]
                    .compactMap { $0?.isEmpty == false ? $0 : nil }.joined(separator: " · ")
                let celdas = [fecha(t.inicio, t.zona), fecha(fin, t.zona), nombre(s.etiqueta), nota,
                              "Squared Focus", s.resultado == .completada ? "True" : "False"]
                filas.append((t.inicio, celdas.map(celda).joined(separator: ",")))
            }
        }
        let cuerpo = filas.sorted { $0.0 < $1.0 }.map(\.1)
        return ([cabeceraCSV] + cuerpo).joined(separator: "\n") + "\n"
    }

    static func fecha(_ d: Date, _ zona: String) -> String {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(identifier: zona) ?? .current
        // Con desfase 0, ISO8601DateFormatter escribe «Z»: se cambia por «+00:00» para que siempre sea hora local.
        let t = f.string(from: d)
        return t.hasSuffix("Z") ? String(t.dropLast()) + "+00:00" : t
    }

    static func celda(_ t: String) -> String {
        guard t.contains(where: { ",\"\n\r".contains($0) }) else { return t }
        return "\"" + t.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }
}
