import Foundation

public enum Reglas {
    /// Concentración mínima para no llevar penalización. El tiempo en pausa no suma.
    public static let minimo: TimeInterval = 10 * 60
    public static let pausaMaxima: TimeInterval = 5 * 60
    /// Si la app ha estado cerrada más que esto, la sesión no continúa: se cierra donde se quedó.
    public static let margenRecuperacion: TimeInterval = 5 * 60
    /// Contando hacia arriba (cronómetro o tiempo extra) se para sola aquí, por si se queda olvidada.
    public static let maximoSinFinal: TimeInterval = 3 * 3600
    public static let minutosTemporizador = 10...240
}

/// Todo se calcula con horas de inicio y fin, nunca sumando segundos:
/// por eso sigue bien si el Mac se suspende.
public struct Sesion: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var origen: Origen
    public var etiqueta: UUID
    public var nota: String?
    public var modo: Modo
    public var duracionPrevista: TimeInterval?
    public var bloqueo: Bool
    public var silencio: Bool
    public private(set) var tramos: [Tramo]
    public private(set) var resultado: Resultado?
    public var intentos: [IntentoApertura]
    /// Cómo de productiva ha sido, de 1 a 5. Vacío si no se ha contestado.
    public var valoracion: Int?
    /// Si el temporizador sigue contando al llegar al final. Vacío en sesiones antiguas, que sí seguían.
    public private(set) var seguir: Bool?

    public init(etiqueta: UUID, modo: Modo, duracionPrevista: TimeInterval?, bloqueo: Bool, silencio: Bool,
                seguir: Bool = false, inicio: Date, zona: TimeZone = .current) {
        id = UUID(); origen = .mac
        self.etiqueta = etiqueta; self.modo = modo
        self.duracionPrevista = modo == .temporizador ? max(duracionPrevista ?? 0, Reglas.minimo) : nil
        self.bloqueo = bloqueo; self.silencio = silencio; self.seguir = seguir
        tramos = [Tramo(tipo: .concentracion, inicio: inicio, zona: zona.identifier)]
        intentos = []
    }

    public var enCurso: Bool { resultado == nil }
    public var enPausa: Bool { enCurso && tramos.last?.tipo == .pausa }
    public var suspendida: Bool { enCurso && tramos.last?.tipo == .suspension }
    public var inicio: Date { tramos[0].inicio }
    public var fin: Date? { enCurso ? nil : tramos.last?.fin }

    public func concentrado(hasta ahora: Date) -> TimeInterval {
        tramos.filter { $0.tipo == .concentracion }
            .reduce(0) { $0 + max(0, ($1.fin ?? ahora).timeIntervalSince($1.inicio)) }
    }

    /// Lo que se enseña: cuenta atrás en el temporizador, hacia arriba en el cronómetro.
    public func tiempoVisible(_ ahora: Date) -> TimeInterval {
        let hecho = concentrado(hasta: ahora)
        return duracionPrevista.map { max(0, $0 - hecho) } ?? hecho
    }

    /// Tiempo de más cuando el temporizador ya ha llegado al final y la sesión sigue.
    public func extra(_ ahora: Date) -> TimeInterval? {
        guard let prevista = duracionPrevista else { return nil }
        // Medio segundo de margen por los redondeos al sumar varios tramos.
        let sobra = concentrado(hasta: ahora) - prevista
        return sobra > -0.5 ? max(0, sobra) : nil
    }

    public func pausaRestante(_ ahora: Date) -> TimeInterval? {
        guard enPausa, let p = tramos.last else { return nil }
        return max(0, Reglas.pausaMaxima - ahora.timeIntervalSince(p.inicio))
    }

    /// Tiempo que suma dentro de un intervalo (un día, una semana), aunque la sesión pase de medianoche.
    public func sumado(en intervalo: DateInterval) -> TimeInterval {
        guard !enCurso else { return 0 }
        return tramos.reduce(0) { total, t in
            guard t.tipo == .concentracion, let fin = t.fin, fin > t.inicio else { return total }
            return total + (DateInterval(start: t.inicio, end: fin).intersection(with: intervalo)?.duration ?? 0)
        }
    }

    // MARK: Cambios

    /// Si la pausa ha llegado a su límite, la sesión sigue desde esa hora exacta.
    /// El temporizador acaba a su hora exacta, salvo que se haya elegido seguir con tiempo extra.
    public mutating func avanzar(hasta ahora: Date, zona: TimeZone = .current) {
        if enPausa, let pausa = tramos.last {
            let limite = pausa.inicio + Reglas.pausaMaxima
            if ahora >= limite { cambiar(a: .concentracion, en: limite, zona: zona) }
        }
        // Medio segundo de margen, como en `extra`.
        if enCurso, tramos.last?.tipo == .concentracion, case let sobra = concentrado(hasta: ahora) - tope, sobra > -0.5 {
            cerrarTramo(en: ahora - max(0, sobra))
            resultado = .completada
        }
    }

    /// Concentración a la que la sesión se para sola.
    private var tope: TimeInterval {
        guard let duracionPrevista else { return Reglas.maximoSinFinal }
        return seguir == false ? duracionPrevista : duracionPrevista + Reglas.maximoSinFinal
    }

    public mutating func pausar(_ ahora: Date, zona: TimeZone = .current) {
        avanzar(hasta: ahora, zona: zona)
        guard enCurso, !enPausa, !suspendida else { return }
        cambiar(a: .pausa, en: ahora, zona: zona)
    }

    public mutating func reanudar(_ ahora: Date, zona: TimeZone = .current) {
        avanzar(hasta: ahora, zona: zona)
        guard enPausa || suspendida else { return }
        cambiar(a: .concentracion, en: ahora, zona: zona)
    }

    /// Al cerrar la tapa o dormirse el Mac. Sigue con `reanudar`.
    public mutating func suspender(_ ahora: Date, zona: TimeZone = .current) {
        avanzar(hasta: ahora, zona: zona)
        guard enCurso, !suspendida else { return }
        cambiar(a: .suspension, en: ahora, zona: zona)
    }

    public func seCancelaria(_ ahora: Date) -> Bool { concentrado(hasta: ahora) < Reglas.minimo }

    public mutating func finalizar(_ ahora: Date, zona: TimeZone = .current) {
        avanzar(hasta: ahora, zona: zona)
        guard enCurso else { return }
        let completa = modo == .cronometro || extra(ahora) != nil
        cerrarTramo(en: ahora)
        resultado = seCancelaria(ahora) ? .cancelada : completa ? .completada : .paradaAntes
    }

    /// Al volver a abrir la app con una sesión a medias (fallo, apagado). El rato cerrada no suma.
    /// Si ha sido corto queda suspendida, lista para seguir; si no, se guarda hasta donde llegó.
    public mutating func recuperar(ultimaSenal: Date, ahora: Date, zona: TimeZone = .current) {
        suspender(ultimaSenal, zona: zona)
        if ahora.timeIntervalSince(ultimaSenal) > Reglas.margenRecuperacion { finalizar(ultimaSenal, zona: zona) }
    }

    private mutating func cambiar(a tipo: Tramo.Tipo, en hora: Date, zona: TimeZone) {
        let hora = cerrarTramo(en: hora)
        tramos.append(Tramo(tipo: tipo, inicio: hora, zona: zona.identifier))
    }

    /// Si el reloj del Mac ha ido hacia atrás, un tramo nunca acaba antes de empezar.
    @discardableResult
    private mutating func cerrarTramo(en hora: Date) -> Date {
        let i = tramos.count - 1
        let hora = max(hora, tramos[i].inicio)
        tramos[i].fin = hora
        return hora
    }
}
