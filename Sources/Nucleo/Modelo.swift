import Foundation

public struct Etiqueta: Codable, Identifiable, Hashable, Sendable {
    /// Fijo aunque cambie el nombre: así el historial de una asignatura no se parte.
    public let id: UUID
    public var nombre: String
    public var color: String
    public var archivada: Bool
    public var grupo: UUID?

    public init(id: UUID = UUID(), nombre: String, color: String, archivada: Bool = false, grupo: UUID? = nil) {
        self.id = id; self.nombre = nombre; self.color = color; self.archivada = archivada; self.grupo = grupo
    }
}

/// Un curso o un área. Archivarlo esconde sus asignaturas de golpe, sin tocar su historial.
public struct Grupo: Codable, Identifiable, Hashable, Sendable {
    public let id: UUID
    public var nombre: String
    public var archivado: Bool

    public init(id: UUID = UUID(), nombre: String, archivado: Bool = false) {
        self.id = id; self.nombre = nombre; self.archivado = archivado
    }
}

public enum Modo: String, Codable, Sendable, CaseIterable { case temporizador, cronometro }
public enum Origen: String, Codable, Sendable { case mac, forest }

public enum Resultado: String, Codable, Sendable {
    case completada
    /// Temporizador parado pasados los 10 minutos, pero antes del final.
    case paradaAntes
    /// Menos de 10 minutos: lleva penalización. El tiempo suma igual, porque sí se ha estudiado.
    case cancelada

    public var penaliza: Bool { self == .cancelada }
}

public struct Tramo: Codable, Hashable, Sendable {
    public enum Tipo: String, Codable, Sendable {
        case concentracion, pausa
        /// Tapa cerrada o Mac dormido: no suma y no tiene límite.
        case suspension
    }
    public var tipo: Tipo
    public var inicio: Date
    public var fin: Date?
    public var zona: String

    public init(tipo: Tipo, inicio: Date, fin: Date? = nil, zona: String) {
        self.tipo = tipo; self.inicio = inicio; self.fin = fin; self.zona = zona
    }
}

public struct IntentoApertura: Codable, Hashable, Sendable {
    public var app: String
    public var hora: Date
    public init(app: String, hora: Date) { self.app = app; self.hora = hora }
}

public struct Configuracion: Codable, Equatable, Sendable {
    public var etiqueta: UUID?
    public var modo: Modo
    public var minutos: Int
    public var bloqueo: Bool
    public var silencio: Bool
    /// Al acabar el temporizador, seguir contando tiempo extra. Vacío es que no.
    public var seguir: Bool?
    /// Apps que se bloquean, por su identificador. Vacío mientras no se haya elegido nunca.
    public var bloqueadas: [String]?
    /// Guardar los intentos de abrir apps bloqueadas. Vacío es que sí.
    public var registrarIntentos: Bool?

    public init(etiqueta: UUID? = nil, modo: Modo = .temporizador, minutos: Int = 45,
                bloqueo: Bool = false, silencio: Bool = false) {
        self.etiqueta = etiqueta; self.modo = modo; self.minutos = minutos
        self.bloqueo = bloqueo; self.silencio = silencio
    }
}
