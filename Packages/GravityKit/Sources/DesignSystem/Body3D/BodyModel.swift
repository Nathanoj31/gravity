import Domain
import Foundation
import simd

/// Dreiecksnetz des 3D-Körpers für Regeneration und Belastung (BO-03, BO-04).
///
/// Das Netz ist eigene Arbeit: `tools/body-model/generate_body.py` erzeugt es prozedural
/// aus Ellipsoiden und Kegeln und schreibt `Resources/BodyModel.bin`. Jede Muskelgruppe ist
/// ein eigenes Teil, alles andere gehört zum Teil „skin“.
///
/// Koordinaten in Metern, y nach oben, z nach vorne, Füße bei y = 0.
public struct BodyModel: Sendable {
    public struct Part: Sendable {
        public let name: String
        public let positions: [SIMD3<Float>]
        public let normals: [SIMD3<Float>]
        /// Je drei Indizes bilden ein Dreieck (gegen den Uhrzeigersinn = Außenseite).
        public let indices: [UInt16]

        /// Muskelgruppe des Teils; `nil` für Haut, Kopf, Hände und Füße.
        public var muscle: MuscleGroup? { MuscleGroup(rawValue: name) }
    }

    public enum LoadError: Error, Equatable {
        case missingResource
        case invalidFormat
    }

    public let parts: [Part]

    /// Körpergröße des Modells; Mittelpunkt für Drehung und Kamera.
    public static let height: Float = 1.8

    /// Das mitgelieferte Modell, einmal geladen und dann wiederverwendet.
    public static let bundled: Result<BodyModel, LoadError> = {
        guard let url = Bundle.module.url(forResource: "BodyModel", withExtension: "bin"),
              let data = try? Data(contentsOf: url) else {
            return .failure(.missingResource)
        }
        return Result { try BodyModel(data: data) }.mapError { _ in .invalidFormat }
    }()

    /// Liest das Binärformat aus `generate_body.py` (Little Endian, wie alle Apple-Geräte).
    public init(data: Data) throws {
        var reader = BinaryReader(bytes: [UInt8](data))
        guard try reader.bytes(4) == Array("GBM2".utf8) else { throw LoadError.invalidFormat }
        let partCount = try Int(reader.value(UInt32.self))
        var parts: [Part] = []
        for _ in 0..<partCount {
            let nameLength = try Int(reader.value(UInt8.self))
            guard let name = try String(bytes: reader.bytes(nameLength), encoding: .utf8) else {
                throw LoadError.invalidFormat
            }
            let vertexCount = try Int(reader.value(UInt32.self))
            let indexCount = try Int(reader.value(UInt32.self))
            let coordinates = try reader.values(Float.self, count: vertexCount * 3)
            let normalComponents = try reader.values(Int8.self, count: vertexCount * 3)
            let indices = try reader.values(UInt16.self, count: indexCount)
            guard indexCount.isMultiple(of: 3), indices.allSatisfy({ Int($0) < vertexCount }) else {
                throw LoadError.invalidFormat
            }
            parts.append(Part(
                name: name,
                positions: (0..<vertexCount).map { SIMD3(coordinates[$0 * 3], coordinates[$0 * 3 + 1], coordinates[$0 * 3 + 2]) },
                normals: (0..<vertexCount).map {
                    simd_normalize(SIMD3(
                        Float(normalComponents[$0 * 3]),
                        Float(normalComponents[$0 * 3 + 1]),
                        Float(normalComponents[$0 * 3 + 2])
                    ))
                },
                indices: indices
            ))
        }
        guard reader.isAtEnd else { throw LoadError.invalidFormat }
        self.parts = parts
    }
}

/// Liest Werte nacheinander aus einem Byte-Array.
private struct BinaryReader {
    private let storage: [UInt8]
    private var offset = 0

    init(bytes: [UInt8]) {
        storage = bytes
    }

    var isAtEnd: Bool { offset == storage.count }

    mutating func bytes(_ count: Int) throws -> [UInt8] {
        guard count >= 0, offset + count <= storage.count else { throw BodyModel.LoadError.invalidFormat }
        defer { offset += count }
        return Array(storage[offset..<offset + count])
    }

    mutating func value<T: BitwiseCopyable>(_ type: T.Type) throws -> T {
        try values(type, count: 1)[0]
    }

    mutating func values<T: BitwiseCopyable>(_: T.Type, count: Int) throws -> [T] {
        let stride = MemoryLayout<T>.stride
        let raw = try bytes(count * stride)
        return raw.withUnsafeBytes { buffer in
            (0..<count).map { buffer.loadUnaligned(fromByteOffset: $0 * stride, as: T.self) }
        }
    }
}
