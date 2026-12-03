import XCTest
import simd
@testable import ForgekitCore

final class ForgekitCoreTests: XCTestCase {

    func testBinarySTLRoundTrip() throws {
        let mesh = fkBox(2, 3, 4)
        let data = fkBinarySTLData(mesh)
        XCTAssertEqual(data.count, 84 + 50 * mesh.triangleCount)
        let parsed = try fkParseSTL(data)
        XCTAssertEqual(parsed.triangleCount, mesh.triangleCount)
        let a = mesh.boundingBox!, b = parsed.boundingBox!
        XCTAssertLessThan(simd_distance(a.min, b.min), 1e-4)
        XCTAssertLessThan(simd_distance(a.max, b.max), 1e-4)
    }

    func testASCIISTLParses() throws {
        let ascii = """
        solid tri
          facet normal 0 0 1
            outer loop
              vertex 0 0 0
              vertex 1 0 0
              vertex 0 1 0
            endloop
          endfacet
        endsolid tri
        """
        let mesh = try fkParseSTL(Data(ascii.utf8))
        XCTAssertEqual(mesh.triangleCount, 1)
    }

    func testClosedBoxIsManifold() {
        let report = fkInspect(fkBox(1, 1, 1))
        XCTAssertEqual(report.nonManifoldEdgeCount, 0)
        XCTAssertEqual(report.boundaryEdgeCount, 0)
        XCTAssertEqual(report.componentCount, 1)
        XCTAssertTrue(report.isWatertight)
    }

    func testOpenMeshIsFlagged() {
        // Negative case: a box missing one face must fail watertight.
        var open = fkBox(1, 1, 1)
        open.indices.removeLast(3)
        let report = fkInspect(open)
        XCTAssertFalse(report.isWatertight)
        XCTAssertGreaterThan(report.boundaryEdgeCount, 0)
    }

    func testLatheDiscIsManifold() {
        let report = fkInspect(fkDisc(12.5, 3))
        XCTAssertTrue(report.isWatertight)
        XCTAssertEqual(report.componentCount, 1)
    }

    func testScaleFactor() {
        XCTAssertEqual(fkScaleFactor(currentHeightMM: 32, targetHeightMM: 75), 75.0 / 32.0, accuracy: 1e-6)
        XCTAssertEqual(fkScaleFactor(currentHeightMM: 0, targetHeightMM: 32), 1)
    }

    func testFigureBuilds() {
        let built = fkBuildFigure(FKFigureParams())
        XCTAssertGreaterThanOrEqual(built.parts.count, 7)
        XCTAssertGreaterThan(built.merged.triangleCount, 500)
        XCTAssertNotNil(built.merged.boundingBox)
    }

    func testProjectRoundTrip() throws {
        var proj = FKProject()
        proj.figure.poseName = "cast"
        proj.importedPartFiles = ["sword.stl"]
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("fk-test-\(UUID().uuidString).minicreator")
        try proj.saved(to: url)
        let back = try FKProject.loaded(from: url)
        XCTAssertEqual(back, proj)
        try? FileManager.default.removeItem(at: url)
    }
}
