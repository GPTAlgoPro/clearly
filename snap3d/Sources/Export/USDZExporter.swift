import Foundation
import SceneKit
import UIKit
import simd

enum USDZExporter {
    static func export(model: ReconstructedModel, named name: String = "Snap3D") throws -> URL {
        try export(geometry: model.exportGeometry, named: name)
    }

    static func export(geometry: ExportGeometry, named name: String = "Snap3D") throws -> URL {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("Snap3DExports", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent("\(name)-\(UUID().uuidString.prefix(8)).usdz")

        let scene = SCNScene()
        let positions = geometry.positions.map { SCNVector3($0.x, $0.y, $0.z) }
        let normals = geometry.normals.map { SCNVector3($0.x, $0.y, $0.z) }

        let src = SCNGeometrySource(vertices: positions)
        let nrm = SCNGeometrySource(normals: normals)

        var uvFloats: [Float] = []
        uvFloats.reserveCapacity(geometry.uvs.count * 2)
        for uv in geometry.uvs {
            uvFloats.append(uv.x)
            uvFloats.append(uv.y)
        }
        let uvData = uvFloats.withUnsafeBufferPointer { Data(buffer: $0) }
        let uv = SCNGeometrySource(
            data: uvData,
            semantic: .texcoord,
            vectorCount: geometry.uvs.count,
            usesFloatComponents: true,
            componentsPerVector: 2,
            bytesPerComponent: MemoryLayout<Float>.size,
            dataOffset: 0,
            dataStride: MemoryLayout<Float>.size * 2
        )

        let element = SCNGeometryElement(indices: geometry.indices, primitiveType: .triangles)
        let geo = SCNGeometry(sources: [src, nrm, uv], elements: [element])

        let material = SCNMaterial()
        material.lightingModel = .blinn
        if let png = geometry.texturePNG, let image = UIImage(data: png) {
            material.diffuse.contents = image
        } else {
            material.diffuse.contents = UIColor.lightGray
        }
        geo.materials = [material]

        let node = SCNNode(geometry: geo)
        scene.rootNode.addChildNode(node)

        guard scene.write(to: url, options: nil) else {
            throw ExportError.writeFailed
        }
        return url
    }
}

enum ExportError: LocalizedError {
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .writeFailed: return "写入 USDZ 失败。"
        }
    }
}
