import Foundation
import simd
#if canImport(Compression)
import Compression
#endif

public enum FKImportError: Error {
    case unsupported(String)
    case malformed(String)
}

// MARK: - OBJ

public func fkParseOBJ(_ data: Data) throws -> FKMesh {
    guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
        throw FKImportError.malformed("obj text")
    }
    var positions: [FKVec3] = []
    var out = FKMesh()
    for rawLine in text.split(whereSeparator: \.isNewline) {
        let parts = rawLine.split(whereSeparator: { $0 == " " || $0 == "\t" })
        guard let tag = parts.first else { continue }
        if tag == "v", parts.count >= 4, let x = Float(parts[1]), let y = Float(parts[2]), let z = Float(parts[3]) {
            positions.append(FKVec3(x, y, z))
        } else if tag == "f", parts.count >= 4 {
            var face: [UInt32] = []
            for token in parts.dropFirst() {
                let first = token.split(separator: "/", omittingEmptySubsequences: false).first ?? ""
                guard var idx = Int(first) else { continue }
                if idx < 0 { idx = positions.count + idx } else { idx -= 1 }
                if idx >= 0 && idx < positions.count { face.append(UInt32(idx)) }
            }
            if face.count >= 3 {
                for k in 1..<(face.count - 1) {
                    out.indices += [face[0], face[k], face[k + 1]]
                }
            }
        }
    }
    out.positions = positions
    if out.triangleCount == 0 { throw FKImportError.malformed("obj has no faces") }
    return out
}

public func fkOBJData(_ mesh: FKMesh, name: String = "forgekit") -> Data {
    var s = "# FORGEKIT OBJ export\no \(name)\n"
    for p in mesh.positions { s += "v \(p.x) \(p.y) \(p.z)\n" }
    for t in 0..<mesh.triangleCount {
        s += "f \(mesh.indices[t * 3] + 1) \(mesh.indices[t * 3 + 1] + 1) \(mesh.indices[t * 3 + 2] + 1)\n"
    }
    return Data(s.utf8)
}

// MARK: - Little-endian helpers

private extension Data {
    mutating func le16(_ v: UInt16) { var x = v.littleEndian; Swift.withUnsafeBytes(of: &x) { append(contentsOf: $0) } }
    mutating func le32(_ v: UInt32) { var x = v.littleEndian; Swift.withUnsafeBytes(of: &x) { append(contentsOf: $0) } }
    mutating func lef(_ v: Float) { le32(v.bitPattern) }
    func u16(_ o: Int) -> Int { Int(self[startIndex + o]) | Int(self[startIndex + o + 1]) << 8 }
    func u32(_ o: Int) -> Int { u16(o) | u16(o + 2) << 16 }
    func f32(_ o: Int) -> Float { Float(bitPattern: UInt32(u32(o))) }
}

// MARK: - GLB

public func fkParseGLB(_ data: Data) throws -> FKMesh {
    guard data.count >= 20, data.u32(0) == 0x46546C67 else { throw FKImportError.malformed("not a GLB file") }
    var jsonData: Data?
    var bin = Data()
    var off = 12
    while off + 8 <= data.count {
        let len = data.u32(off), type = data.u32(off + 4)
        let start = off + 8
        guard start + len <= data.count else { break }
        let chunk = data.subdata(in: (data.startIndex + start)..<(data.startIndex + start + len))
        if type == 0x4E4F534A { jsonData = chunk } else if type == 0x004E4942 { bin = chunk }
        off = start + ((len + 3) & ~3)
    }
    guard let jd = jsonData, let root = try JSONSerialization.jsonObject(with: jd) as? [String: Any] else {
        throw FKImportError.malformed("GLB JSON chunk")
    }
    let accessors = root["accessors"] as? [[String: Any]] ?? []
    let views = root["bufferViews"] as? [[String: Any]] ?? []
    let meshes = root["meshes"] as? [[String: Any]] ?? []
    let nodes = root["nodes"] as? [[String: Any]] ?? []

    func readAccessor(_ index: Int) -> (count: Int, comps: Int, get: (Int, Int) -> Double)? {
        guard index >= 0, index < accessors.count else { return nil }
        let a = accessors[index]
        guard let count = a["count"] as? Int, let ct = a["componentType"] as? Int, let type = a["type"] as? String else { return nil }
        let comps = ["SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4][type] ?? 1
        guard let vi = a["bufferView"] as? Int, vi < views.count else { return nil }
        let v = views[vi]
        let base = (v["byteOffset"] as? Int ?? 0) + (a["byteOffset"] as? Int ?? 0)
        let size = [5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4][ct] ?? 4
        let stride = (v["byteStride"] as? Int) ?? (size * comps)
        let binCopy = bin
        let get: (Int, Int) -> Double = { i, c in
            let o = base + i * stride + c * size
            guard o + size <= binCopy.count else { return 0 }
            switch ct {
            case 5126: return Double(binCopy.f32(o))
            case 5125: return Double(binCopy.u32(o))
            case 5123: return Double(binCopy.u16(o))
            case 5121: return Double(binCopy[binCopy.startIndex + o])
            case 5122: return Double(Int16(truncatingIfNeeded: binCopy.u16(o)))
            default: return Double(Int8(bitPattern: binCopy[binCopy.startIndex + o]))
            }
        }
        return (count, comps, get)
    }

    func meshFrom(_ meshIndex: Int) -> FKMesh {
        var out = FKMesh()
        guard meshIndex >= 0, meshIndex < meshes.count else { return out }
        for prim in meshes[meshIndex]["primitives"] as? [[String: Any]] ?? [] {
            if let mode = prim["mode"] as? Int, mode != 4 { continue }
            guard let attrs = prim["attributes"] as? [String: Any], let pi = attrs["POSITION"] as? Int,
                  let pos = readAccessor(pi), pos.comps >= 3 else { continue }
            let base = UInt32(out.positions.count)
            for i in 0..<pos.count {
                out.positions.append(FKVec3(Float(pos.get(i, 0)), Float(pos.get(i, 1)), Float(pos.get(i, 2))))
            }
            if let ii = prim["indices"] as? Int, let idx = readAccessor(ii) {
                for i in 0..<idx.count { out.indices.append(base + UInt32(max(0, idx.get(i, 0)))) }
            } else {
                for i in 0..<pos.count { out.indices.append(base + UInt32(i)) }
            }
        }
        // Drop a trailing partial triangle if any.
        let extra = out.indices.count % 3
        if extra != 0 { out.indices.removeLast(extra) }
        return out
    }

    func nodeMatrix(_ n: [String: Any]) -> matrix_float4x4 {
        if let m = n["matrix"] as? [Double], m.count == 16 {
            var r = matrix_identity_float4x4
            for c in 0..<4 { r.columns.0[c] = Float(m[c]); r.columns.1[c] = Float(m[4 + c]); r.columns.2[c] = Float(m[8 + c]); r.columns.3[c] = Float(m[12 + c]) }
            return r
        }
        var t = matrix_identity_float4x4
        if let tr = n["translation"] as? [Double], tr.count == 3 { t = fkTranslation(Float(tr[0]), Float(tr[1]), Float(tr[2])) }
        var r = matrix_identity_float4x4
        if let q = n["rotation"] as? [Double], q.count == 4 {
            r = matrix_float4x4(simd_quatf(ix: Float(q[0]), iy: Float(q[1]), iz: Float(q[2]), r: Float(q[3])))
        }
        var s = matrix_identity_float4x4
        if let sc = n["scale"] as? [Double], sc.count == 3 { s = fkScale(Float(sc[0]), Float(sc[1]), Float(sc[2])) }
        return t * r * s
    }

    var result = FKMesh()
    func visit(_ index: Int, _ parent: matrix_float4x4, depth: Int) {
        guard index >= 0, index < nodes.count, depth < 32 else { return }
        let n = nodes[index]
        let world = parent * nodeMatrix(n)
        if let mi = n["mesh"] as? Int { result.append(meshFrom(mi), transform: world) }
        for child in n["children"] as? [Int] ?? [] { visit(child, world, depth: depth + 1) }
    }
    let scenes = root["scenes"] as? [[String: Any]] ?? []
    let sceneIndex = root["scene"] as? Int ?? 0
    if sceneIndex < scenes.count, let roots = scenes[sceneIndex]["nodes"] as? [Int] {
        for r in roots { visit(r, matrix_identity_float4x4, depth: 0) }
    } else if !nodes.isEmpty {
        for i in 0..<nodes.count { visit(i, matrix_identity_float4x4, depth: 0) }
    } else {
        for i in 0..<meshes.count { result.append(meshFrom(i)) }
    }
    if result.triangleCount == 0 { throw FKImportError.malformed("GLB has no triangles") }
    return result
}

public func fkGLBData(_ mesh: FKMesh, name: String = "forgekit") -> Data {
    var bin = Data()
    for p in mesh.positions { bin.lef(p.x); bin.lef(p.y); bin.lef(p.z) }
    let posBytes = bin.count
    for i in mesh.indices { bin.le32(i) }
    let idxBytes = bin.count - posBytes
    while bin.count % 4 != 0 { bin.append(0) }
    let bb = mesh.boundingBox ?? (FKVec3(0, 0, 0), FKVec3(0, 0, 0))
    let json: [String: Any] = [
        "asset": ["version": "2.0", "generator": "FORGEKIT"],
        "scene": 0,
        "scenes": [["nodes": [0]]],
        "nodes": [["mesh": 0, "name": name]],
        "meshes": [["primitives": [["attributes": ["POSITION": 0], "indices": 1, "mode": 4]]]],
        "accessors": [
            ["bufferView": 0, "componentType": 5126, "count": mesh.positions.count, "type": "VEC3",
             "min": [bb.0.x, bb.0.y, bb.0.z], "max": [bb.1.x, bb.1.y, bb.1.z]],
            ["bufferView": 1, "componentType": 5125, "count": mesh.indices.count, "type": "SCALAR"],
        ],
        "bufferViews": [
            ["buffer": 0, "byteOffset": 0, "byteLength": posBytes, "target": 34962],
            ["buffer": 0, "byteOffset": posBytes, "byteLength": idxBytes, "target": 34963],
        ],
        "buffers": [["byteLength": bin.count]],
    ]
    var jd = (try? JSONSerialization.data(withJSONObject: json, options: [.sortedKeys])) ?? Data()
    while jd.count % 4 != 0 { jd.append(0x20) }
    var out = Data()
    out.le32(0x46546C67); out.le32(2)
    out.le32(UInt32(12 + 8 + jd.count + 8 + bin.count))
    out.le32(UInt32(jd.count)); out.le32(0x4E4F534A); out.append(jd)
    out.le32(UInt32(bin.count)); out.le32(0x004E4942); out.append(bin)
    return out
}

// MARK: - ZIP (stored writer, stored+deflate reader)

private let crcTable: [UInt32] = (0..<256).map { i -> UInt32 in
    var c = UInt32(i)
    for _ in 0..<8 { c = (c & 1) != 0 ? (0xEDB88320 ^ (c >> 1)) : (c >> 1) }
    return c
}

public func fkCRC32(_ data: Data) -> UInt32 {
    var c: UInt32 = 0xFFFFFFFF
    for b in data { c = crcTable[Int((c ^ UInt32(b)) & 0xFF)] ^ (c >> 8) }
    return c ^ 0xFFFFFFFF
}

#if canImport(Compression)
/// Raw deflate (what zip method 8 stores) through Apple's Compression.
public func fkDeflateRaw(_ data: Data) -> Data? {
    let cap = data.count + data.count / 8 + 1024
    var dst = [UInt8](repeating: 0, count: cap)
    let n = data.withUnsafeBytes { src -> Int in
        guard let sp = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
        return compression_encode_buffer(&dst, cap, sp, data.count, nil, COMPRESSION_ZLIB)
    }
    return n > 0 ? Data(dst.prefix(n)) : nil
}
#endif

public func fkZipStored(_ files: [(name: String, data: Data)]) -> Data {
    fkZip(files, deflate: false)
}

/// Zip writer. With deflate true (where Compression exists) entries use
/// method 8, otherwise they are stored.
public func fkZip(_ files: [(name: String, data: Data)], deflate: Bool) -> Data {
    var out = Data()
    var central = Data()
    for f in files {
        let nameData = Data(f.name.utf8)
        let crc = fkCRC32(f.data)
        var method: UInt16 = 0
        var payload = f.data
        #if canImport(Compression)
        if deflate, let packed = fkDeflateRaw(f.data), packed.count < f.data.count {
            method = 8
            payload = packed
        }
        #endif
        let offset = UInt32(out.count)
        out.le32(0x04034B50); out.le16(20); out.le16(0); out.le16(method); out.le16(0); out.le16(0x21)
        out.le32(crc); out.le32(UInt32(payload.count)); out.le32(UInt32(f.data.count))
        out.le16(UInt16(nameData.count)); out.le16(0)
        out.append(nameData); out.append(payload)
        central.le32(0x02014B50); central.le16(20); central.le16(20); central.le16(0); central.le16(method)
        central.le16(0); central.le16(0x21)
        central.le32(crc); central.le32(UInt32(payload.count)); central.le32(UInt32(f.data.count))
        central.le16(UInt16(nameData.count)); central.le16(0); central.le16(0); central.le16(0); central.le16(0)
        central.le32(0); central.le32(offset)
        central.append(nameData)
    }
    let cdOffset = UInt32(out.count)
    out.append(central)
    out.le32(0x06054B50); out.le16(0); out.le16(0)
    out.le16(UInt16(files.count)); out.le16(UInt16(files.count))
    out.le32(UInt32(central.count)); out.le32(cdOffset); out.le16(0)
    return out
}

public func fkUnzip(_ data: Data) throws -> [String: Data] {
    // Find end of central directory.
    var eocd = -1
    var i = data.count - 22
    while i >= 0 && i >= data.count - 70000 {
        if data.u32(i) == 0x06054B50 { eocd = i; break }
        i -= 1
    }
    guard eocd >= 0 else { throw FKImportError.malformed("zip directory") }
    let entries = data.u16(eocd + 10)
    var p = data.u32(eocd + 16)
    var result: [String: Data] = [:]
    for _ in 0..<entries {
        guard p + 46 <= data.count, data.u32(p) == 0x02014B50 else { throw FKImportError.malformed("zip entry") }
        let method = data.u16(p + 10)
        let csize = data.u32(p + 20), usize = data.u32(p + 24)
        let nlen = data.u16(p + 28), elen = data.u16(p + 30), clen = data.u16(p + 32)
        let lho = data.u32(p + 42)
        let nameStart = data.startIndex + p + 46
        let name = String(data: data.subdata(in: nameStart..<(nameStart + nlen)), encoding: .utf8) ?? ""
        p += 46 + nlen + elen + clen
        guard lho + 30 <= data.count else { throw FKImportError.malformed("zip local header") }
        let dataStart = lho + 30 + data.u16(lho + 26) + data.u16(lho + 28)
        guard dataStart + csize <= data.count else { throw FKImportError.malformed("zip data") }
        let comp = data.subdata(in: (data.startIndex + dataStart)..<(data.startIndex + dataStart + csize))
        if method == 0 {
            result[name] = comp
        } else if method == 8 {
            #if canImport(Compression)
            var dst = [UInt8](repeating: 0, count: max(usize, 1))
            let n = comp.withUnsafeBytes { src -> Int in
                guard let sp = src.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(&dst, dst.count, sp, comp.count, nil, COMPRESSION_ZLIB)
            }
            guard n == usize else { throw FKImportError.malformed("zip inflate") }
            result[name] = Data(dst.prefix(n))
            #else
            throw FKImportError.unsupported("deflate")
            #endif
        } else {
            throw FKImportError.unsupported("zip method \(method)")
        }
    }
    return result
}

// MARK: - 3MF

public func fk3MFData(_ mesh: FKMesh, name: String = "FORGEKIT", compressed: Bool = false) -> Data {
    var model = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
    model += "<model unit=\"millimeter\" xml:lang=\"en-US\" xmlns=\"http://schemas.microsoft.com/3dmanufacturing/core/2015/02\">\n"
    model += "<metadata name=\"Title\">\(name)</metadata>\n<resources>\n<object id=\"1\" type=\"model\">\n<mesh>\n<vertices>\n"
    for p in mesh.positions { model += "<vertex x=\"\(p.x)\" y=\"\(p.y)\" z=\"\(p.z)\"/>\n" }
    model += "</vertices>\n<triangles>\n"
    for t in 0..<mesh.triangleCount {
        model += "<triangle v1=\"\(mesh.indices[t * 3])\" v2=\"\(mesh.indices[t * 3 + 1])\" v3=\"\(mesh.indices[t * 3 + 2])\"/>\n"
    }
    model += "</triangles>\n</mesh>\n</object>\n</resources>\n<build>\n<item objectid=\"1\"/>\n</build>\n</model>\n"
    let types = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Default Extension=\"model\" ContentType=\"application/vnd.ms-package.3dmanufacturing-3dmodel+xml\"/></Types>"
    let rels = "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n<Relationships xmlns=\"http://schemas.openxmlformats.org/package/2006/relationships\"><Relationship Target=\"/3D/3dmodel.model\" Id=\"rel0\" Type=\"http://schemas.microsoft.com/3dmanufacturing/2013/01/3dmodel\"/></Relationships>"
    return fkZip([
        ("[Content_Types].xml", Data(types.utf8)),
        ("_rels/.rels", Data(rels.utf8)),
        ("3D/3dmodel.model", Data(model.utf8)),
    ], deflate: compressed)
}

private final class ThreeMFParser: NSObject, XMLParserDelegate {
    struct Obj { var mesh = FKMesh(); var components: [(Int, matrix_float4x4)] = [] }
    var objects: [Int: Obj] = [:]
    var items: [(Int, matrix_float4x4)] = []
    var current: Int?

    static func matrix(_ s: String?) -> matrix_float4x4 {
        guard let s = s else { return matrix_identity_float4x4 }
        let v = s.split(separator: " ").compactMap { Float($0) }
        guard v.count == 12 else { return matrix_identity_float4x4 }
        return fk3MFRowToColumn(v)
    }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
        let local = name.split(separator: ":").last.map(String.init) ?? name
        switch local {
        case "object":
            if let id = Int(a["id"] ?? "") { current = id; objects[id] = Obj() }
        case "vertex":
            if let c = current, let x = Float(a["x"] ?? ""), let y = Float(a["y"] ?? ""), let z = Float(a["z"] ?? "") {
                objects[c]?.mesh.positions.append(FKVec3(x, y, z))
            }
        case "triangle":
            if let c = current, let v1 = UInt32(a["v1"] ?? ""), let v2 = UInt32(a["v2"] ?? ""), let v3 = UInt32(a["v3"] ?? "") {
                objects[c]?.mesh.indices += [v1, v2, v3]
            }
        case "component":
            if let c = current, let id = Int(a["objectid"] ?? "") {
                objects[c]?.components.append((id, ThreeMFParser.matrix(a["transform"])))
            }
        case "item":
            if let id = Int(a["objectid"] ?? "") { items.append((id, ThreeMFParser.matrix(a["transform"]))) }
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if (name.split(separator: ":").last.map(String.init) ?? name) == "object" { current = nil }
    }
}

func fk3MFRowToColumn(_ v: [Float]) -> matrix_float4x4 {
    // p' = p * M with rows r0=(v0,v1,v2), r1=(v3..v5), r2=(v6..v8), r3=(v9..v11).
    // Column-vector form: x' = v0 x + v3 y + v6 z + v9, etc.
    var m = matrix_identity_float4x4
    m.columns.0 = SIMD4<Float>(v[0], v[1], v[2], 0)
    m.columns.1 = SIMD4<Float>(v[3], v[4], v[5], 0)
    m.columns.2 = SIMD4<Float>(v[6], v[7], v[8], 0)
    m.columns.3 = SIMD4<Float>(v[9], v[10], v[11], 1)
    return m
}

public func fkParse3MF(_ data: Data) throws -> FKMesh {
    let files = try fkUnzip(data)
    guard let key = files.keys.first(where: { $0.lowercased().hasSuffix(".model") }), let model = files[key] else {
        throw FKImportError.malformed("3MF has no model part")
    }
    let delegate = ThreeMFParser()
    let xml = XMLParser(data: model)
    xml.delegate = delegate
    guard xml.parse() else { throw FKImportError.malformed("3MF xml") }
    var out = FKMesh()
    func emit(_ id: Int, _ t: matrix_float4x4, depth: Int) {
        guard depth < 8, let obj = delegate.objects[id] else { return }
        if obj.mesh.triangleCount > 0 { out.append(obj.mesh, transform: t) }
        for (cid, ct) in obj.components { emit(cid, t * ct, depth: depth + 1) }
    }
    if delegate.items.isEmpty {
        for id in delegate.objects.keys.sorted() { emit(id, matrix_identity_float4x4, depth: 0) }
    } else {
        for (id, t) in delegate.items { emit(id, t, depth: 0) }
    }
    if out.triangleCount == 0 { throw FKImportError.malformed("3MF has no triangles") }
    return out
}

// MARK: - Dispatch

public enum FKMeshFormat: String, CaseIterable {
    case stl, obj, glb, threeMF = "3mf"
    public static func from(extension ext: String) -> FKMeshFormat? {
        FKMeshFormat(rawValue: ext.lowercased())
    }
}

public func fkImportMesh(from url: URL) throws -> FKMesh {
    guard let format = FKMeshFormat.from(extension: url.pathExtension) else {
        throw FKImportError.unsupported(url.pathExtension)
    }
    let data = try Data(contentsOf: url)
    switch format {
    case .stl: return try fkParseSTL(data)
    case .obj: return try fkParseOBJ(data)
    case .glb: return try fkParseGLB(data)
    case .threeMF: return try fkParse3MF(data)
    }
}

public func fkExportData(_ mesh: FKMesh, format: FKMeshFormat) -> Data {
    switch format {
    case .stl: return fkBinarySTLData(mesh)
    case .obj: return fkOBJData(mesh)
    case .glb: return fkGLBData(mesh)
    case .threeMF: return fk3MFData(mesh)
    }
}
