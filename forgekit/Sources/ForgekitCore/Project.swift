import Foundation

/// .minicreator project file (JSON for v1; mesh payloads arrive with the
/// parts-library milestone).
public struct FKProject: Codable, Equatable {
    public var formatVersion: Int = 1
    public var figure: FKFigureParams = FKFigureParams()
    public var importedPartFiles: [String] = []
    public init() {}

    public func saved(to url: URL) throws {
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        try enc.encode(self).write(to: url, options: .atomic)
    }

    public static func loaded(from url: URL) throws -> FKProject {
        try JSONDecoder().decode(FKProject.self, from: Data(contentsOf: url))
    }
}
