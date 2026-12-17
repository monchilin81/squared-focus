import Foundation

public struct Datos: Codable, Equatable, Sendable {
    /// 2: suspensión, valoración y tiempo extra. 3: grupos, y la configuración en su propio archivo.
    public static let versionActual = 3
    public var version = Datos.versionActual
    public var etiquetas: [Etiqueta] = []
    public var grupos: [Grupo] = []
    public var sesiones: [Sesion] = []
    /// Cambia a cada clic, así que va en otro archivo: no hay que reescribir todo el historial.
    public var configuracion = Configuracion()
    public init() {}

    private enum CodingKeys: CodingKey { case version, etiquetas, grupos, sesiones, configuracion }
    public init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        version = try c.decode(Int.self, forKey: .version)
        etiquetas = try c.decode([Etiqueta].self, forKey: .etiquetas)
        grupos = try c.decodeIfPresent([Grupo].self, forKey: .grupos) ?? []
        sesiones = try c.decode([Sesion].self, forKey: .sesiones)
        configuracion = try c.decodeIfPresent(Configuracion.self, forKey: .configuracion) ?? Configuracion()
    }
    public func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: CodingKeys.self)
        try c.encode(version, forKey: .version)
        try c.encode(etiquetas, forKey: .etiquetas)
        try c.encode(grupos, forKey: .grupos)
        try c.encode(sesiones, forKey: .sesiones)
    }
}

public struct SesionActiva: Codable, Equatable, Sendable {
    public var sesion: Sesion
    public var ultimaSenal: Date
    public init(sesion: Sesion, ultimaSenal: Date) { self.sesion = sesion; self.ultimaSenal = ultimaSenal }
}

public enum ErrorAlmacen: Error, Equatable {
    /// Los datos son de una versión más nueva de la app: no se tocan.
    case versionPosterior(Int)
}

/// Guarda todo en una carpeta local del usuario, en archivos JSON legibles.
public struct Almacen: Sendable {
    public let carpeta: URL
    var archivoDatos: URL { carpeta.appendingPathComponent("datos.json") }
    var archivoActiva: URL { carpeta.appendingPathComponent("sesion-activa.json") }
    var archivoConfiguracion: URL { carpeta.appendingPathComponent("configuracion.json") }
    var carpetaCopias: URL { carpeta.appendingPathComponent("copias", isDirectory: true) }
    /// Días distintos de los que se guarda copia.
    public static let copiasMaximas = 14

    public init(carpeta: URL) throws {
        self.carpeta = carpeta
        try FileManager.default.createDirectory(at: carpeta, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
    }

    /// Si el archivo está dañado, se aparta con otro nombre (nunca se borra), se devuelve dónde ha quedado
    /// y se vuelve a la última copia diaria que se pueda leer.
    public func cargar() throws -> (datos: Datos, apartado: URL?, copia: URL?) {
        var r = try cargarDatos()
        if let bruto = try? Data(contentsOf: archivoConfiguracion),
           let c = try? Self.lector.decode(Configuracion.self, from: bruto) { r.datos.configuracion = c }
        return r
    }

    private func cargarDatos() throws -> (datos: Datos, apartado: URL?, copia: URL?) {
        guard FileManager.default.fileExists(atPath: archivoDatos.path) else { return (Datos(), nil, nil) }
        let bruto = try Data(contentsOf: archivoDatos)
        struct SoloVersion: Codable { var version: Int }
        if let v = try? Self.lector.decode(SoloVersion.self, from: bruto).version, v > Datos.versionActual {
            throw ErrorAlmacen.versionPosterior(v)
        }
        do {
            var datos = try Self.lector.decode(Datos.self, from: bruto)
            datos.version = Datos.versionActual
            return (datos, nil, nil)
        } catch {
            let destino = carpeta.appendingPathComponent("datos-danados-\(UUID().uuidString.prefix(8)).json")
            try FileManager.default.moveItem(at: archivoDatos, to: destino)
            for copia in copias().reversed() {
                guard var datos = try? Self.lector.decode(Datos.self, from: Data(contentsOf: copia)) else { continue }
                datos.version = Datos.versionActual
                try FileManager.default.copyItem(at: copia, to: archivoDatos)
                return (datos, destino, copia)
            }
            return (Datos(), destino, nil)
        }
    }

    /// De la más antigua a la más reciente.
    func copias() -> [URL] {
        ((try? FileManager.default.contentsOfDirectory(at: carpetaCopias, includingPropertiesForKeys: nil)) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("datos-") && $0.pathExtension == "json" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// Una copia al día, hecha antes del primer cambio. Si falla, no impide guardar.
    private func copiar(_ dia: Date) {
        let nombre = "datos-\(dia.formatted(.iso8601.year().month().day())).json"
        let destino = carpetaCopias.appendingPathComponent(nombre), fm = FileManager.default
        guard fm.fileExists(atPath: archivoDatos.path), !fm.fileExists(atPath: destino.path) else { return }
        try? fm.createDirectory(at: carpetaCopias, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        guard (try? fm.copyItem(at: archivoDatos, to: destino)) != nil else { return }
        for vieja in copias().dropLast(Self.copiasMaximas) { try? fm.removeItem(at: vieja) }
    }

    public func guardarConfiguracion(_ c: Configuracion) throws {
        try Self.escritor.encode(c).write(to: archivoConfiguracion, options: .atomic)
    }

    public func guardar(_ datos: Datos, hoy: Date = Date()) throws {
        copiar(hoy)
        // Los datos antiguos llevaban la configuración dentro: se separa antes de reescribirlos.
        if !FileManager.default.fileExists(atPath: archivoConfiguracion.path) { try guardarConfiguracion(datos.configuracion) }
        try Self.escritor.encode(datos).write(to: archivoDatos, options: .atomic)
    }

    /// Quita todo lo de la carpeta: historial, asignaturas, ajustes, copias y archivos apartados.
    /// Por defecto va a la Papelera, para poder recuperarlo si ha sido sin querer. Lo que se pase en `salvo` se queda
    /// (por ejemplo, la marca de que la app puso No molestar, que no es un dato tuyo y hace falta para quitarlo).
    public func borrarTodo(salvo: Set<String> = [], quitar: (URL) throws -> Void = { try FileManager.default.trashItem(at: $0, resultingItemURL: nil) }) throws {
        for u in try FileManager.default.contentsOfDirectory(at: carpeta, includingPropertiesForKeys: nil)
        where !salvo.contains(u.lastPathComponent) { try quitar(u) }
    }

    public func cargarActiva() -> SesionActiva? {
        (try? Data(contentsOf: archivoActiva)).flatMap { try? Self.lector.decode(SesionActiva.self, from: $0) }
    }

    public func guardarActiva(_ activa: SesionActiva?) throws {
        if let activa {
            try Self.escritor.encode(activa).write(to: archivoActiva, options: .atomic)
        } else if FileManager.default.fileExists(atPath: archivoActiva.path) {
            try FileManager.default.removeItem(at: archivoActiva)
        }
    }

    static var escritor: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .secondsSince1970
        e.outputFormatting = [.prettyPrinted, .sortedKeys]
        return e
    }
    static var lector: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .secondsSince1970
        return d
    }
}
