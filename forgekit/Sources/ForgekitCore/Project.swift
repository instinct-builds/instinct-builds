import Foundation
import simd

/// An imported model placed in the scene (mesh payload embedded in the
/// project file so a .minicreator is self-contained).
public struct FKImportedPart: Codable, Equatable {
    public var name: String
    public var positions: [Float]
    public var indices: [UInt32]
    public var translation: [Float] = [0, 0, 0]
    public var rotationDegrees: [Float] = [0, 0, 0]
    public var scale: Float = 1
    public var colorRGB: [Float] = [0.6, 0.6, 0.65]

    public init(name: String, mesh: FKMesh) {
        self.name = name
        positions = mesh.positions.flatMap { [$0.x, $0.y, $0.z] }
        indices = mesh.indices
    }

    public var mesh: FKMesh {
        var m = FKMesh()
        var i = 0
        while i + 2 < positions.count {
            m.positions.append(FKVec3(positions[i], positions[i + 1], positions[i + 2]))
            i += 3
        }
        m.indices = indices
        return m
    }

    public var placementMatrix: matrix_float4x4 {
        let t = fkTranslation(translation[0], translation[1], translation[2])
        let r = fkRotationZ(degrees: rotationDegrees[2]) * fkRotationY(degrees: rotationDegrees[1]) * fkRotationX(degrees: rotationDegrees[0])
        return t * r * fkScale(scale)
    }

    /// Mesh in scene (mm) space.
    public var placedMesh: FKMesh { mesh.transformed(placementMatrix) }
}

/// .minicreator project file: JSON, mesh payloads embedded.
public struct FKProject: Codable, Equatable {
    public var formatVersion: Int = 2
    public var figure: FKFigureParams = FKFigureParams()
    public var importedPartFiles: [String] = []
    public var importedParts: [FKImportedPart] = []
    public init() {}

    enum CodingKeys: String, CodingKey {
        case formatVersion, figure, importedPartFiles, importedParts
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        formatVersion = try c.decodeIfPresent(Int.self, forKey: .formatVersion) ?? 1
        figure = try c.decodeIfPresent(FKFigureParams.self, forKey: .figure) ?? FKFigureParams()
        importedPartFiles = try c.decodeIfPresent([String].self, forKey: .importedPartFiles) ?? []
        importedParts = try c.decodeIfPresent([FKImportedPart].self, forKey: .importedParts) ?? []
    }

    public func saved(to url: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(self).write(to: url, options: .atomic)
    }

    public static func loaded(from url: URL) throws -> FKProject {
        try JSONDecoder().decode(FKProject.self, from: Data(contentsOf: url))
    }

    /// Everything that exports: the figure plus imported parts, in mm.
    public func exportMesh() -> FKMesh {
        var m = fkBuildFigure(figure).merged
        for part in importedParts { m.append(part.placedMesh) }
        return m
    }
}
