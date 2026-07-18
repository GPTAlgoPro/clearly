import Foundation
import CoreImage
import RealityKit
import UIKit
import simd

struct BuiltMesh {
    let resource: MeshResource
    let texture: TextureResource?
    let vertexCount: Int
    let triangleCount: Int
    /// Raw geometry for USDZ/OBJ export (RealityKit MeshResource is not easily introspected).
    let exportGeometry: ExportGeometry
}

struct ExportGeometry {
    var positions: [SIMD3<Float>]
    var normals: [SIMD3<Float>]
    var uvs: [SIMD2<Float>]
    var indices: [UInt32]
    var texturePNG: Data?
}

enum DepthMeshBuilder {
    /// Grid stride — lower = denser mesh / more GPU cost.
    static let stride = 2
    /// Depth exaggeration for a more “3D object” look from monocular relative depth.
    static let depthScale: Float = 0.55
    static let xyScale: Float = 1.0

    static func build(
        colorImage: CIImage,
        depth: DepthMap,
        mask: CIImage,
        context: CIContext
    ) throws -> BuiltMesh {
        let width = Int(colorImage.extent.width.rounded())
        let height = Int(colorImage.extent.height.rounded())
        guard width > 8, height > 8 else {
            throw PipelineError.meshFailed("影像尺寸过小")
        }

        let maskMap = resampleMask(mask, width: width, height: height, context: context)
        let depthMap = resampleDepth(depth, width: width, height: height)

        let cols = (width - 1) / stride
        let rows = (height - 1) / stride
        var positions: [SIMD3<Float>] = []
        var normals: [SIMD3<Float>] = []
        var uvs: [SIMD2<Float>] = []
        var indices: [UInt32] = []
        positions.reserveCapacity((cols + 1) * (rows + 1))
        uvs.reserveCapacity((cols + 1) * (rows + 1))

        var indexGrid = [Int](repeating: -1, count: (cols + 1) * (rows + 1))
        let invW = 1.0 / Float(width - 1)
        let invH = 1.0 / Float(height - 1)

        for j in 0...rows {
            for i in 0...cols {
                let x = min(i * stride, width - 1)
                let y = min(j * stride, height - 1)
                let m = maskMap[y * width + x]
                if m < 0.15 { continue }

                let d = depthMap[y * width + x]
                // Invert so nearer (typically brighter after normalize) comes forward.
                let z = (0.5 - d) * depthScale
                let px = (Float(x) * invW - 0.5) * xyScale
                let py = (0.5 - Float(y) * invH) * xyScale * (Float(height) / Float(width))

                let idx = positions.count
                indexGrid[j * (cols + 1) + i] = idx
                positions.append(SIMD3<Float>(px, py, z))
                uvs.append(SIMD2<Float>(Float(x) * invW, 1.0 - Float(y) * invH))
                normals.append(SIMD3<Float>(0, 0, 1))
            }
        }

        guard positions.count >= 3 else {
            throw PipelineError.meshFailed("有效深度点过少，请换一张主体更清晰的照片")
        }

        for j in 0..<rows {
            for i in 0..<cols {
                let i00 = indexGrid[j * (cols + 1) + i]
                let i10 = indexGrid[j * (cols + 1) + i + 1]
                let i01 = indexGrid[(j + 1) * (cols + 1) + i]
                let i11 = indexGrid[(j + 1) * (cols + 1) + i + 1]
                if i00 >= 0, i10 >= 0, i01 >= 0 {
                    indices.append(contentsOf: [UInt32(i00), UInt32(i01), UInt32(i10)])
                }
                if i10 >= 0, i01 >= 0, i11 >= 0 {
                    indices.append(contentsOf: [UInt32(i10), UInt32(i01), UInt32(i11)])
                }
            }
        }

        normals = computeNormals(positions: positions, indices: indices)

        var descriptor = MeshDescriptor(name: "snap3d")
        descriptor.positions = MeshBuffers.Positions(positions)
        descriptor.normals = MeshBuffers.Normals(normals)
        descriptor.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
        descriptor.primitives = .triangles(indices)

        let resource: MeshResource
        do {
            resource = try MeshResource.generate(from: [descriptor])
        } catch {
            throw PipelineError.meshFailed(error.localizedDescription)
        }

        let texture = try makeTexture(from: colorImage, context: context)
        let png = context.makeCGImage(colorImage).flatMap { cg in
            UIImage(cgImage: cg).pngData()
        }

        let geometry = ExportGeometry(
            positions: positions,
            normals: normals,
            uvs: uvs,
            indices: indices,
            texturePNG: png
        )

        return BuiltMesh(
            resource: resource,
            texture: texture,
            vertexCount: positions.count,
            triangleCount: indices.count / 3,
            exportGeometry: geometry
        )
    }

    private static func makeTexture(from image: CIImage, context: CIContext) throws -> TextureResource? {
        guard let cg = context.makeCGImage(image) else { return nil }
        return try? TextureResource.generate(from: cg, options: TextureResource.CreateOptions(semantic: .color))
    }

    private static func resampleDepth(_ depth: DepthMap, width: Int, height: Int) -> [Float] {
        var out = [Float](repeating: 0.5, count: width * height)
        for y in 0..<height {
            let v = Float(y) / Float(max(height - 1, 1))
            let sy = min(Int(v * Float(depth.height - 1)), depth.height - 1)
            for x in 0..<width {
                let u = Float(x) / Float(max(width - 1, 1))
                let sx = min(Int(u * Float(depth.width - 1)), depth.width - 1)
                out[y * width + x] = depth.value(x: sx, y: sy)
            }
        }
        return out
    }

    private static func resampleMask(_ mask: CIImage, width: Int, height: Int, context: CIContext) -> [Float] {
        let target = CGSize(width: width, height: height)
        let resized = mask.resized(to: target)
        guard let pb = context.makePixelBuffer(resized) else {
            return [Float](repeating: 1, count: width * height)
        }
        CVPixelBufferLockBaseAddress(pb, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(pb, .readOnly) }

        var out = [Float](repeating: 0, count: width * height)
        let w = CVPixelBufferGetWidth(pb)
        let h = CVPixelBufferGetHeight(pb)
        let bpp = CVPixelBufferGetBytesPerRow(pb)
        guard let base = CVPixelBufferGetBaseAddress(pb) else {
            return [Float](repeating: 1, count: width * height)
        }
        let format = CVPixelBufferGetPixelFormatType(pb)
        for y in 0..<height {
            let sy = min(y * h / height, h - 1)
            let row = base.advanced(by: sy * bpp).assumingMemoryBound(to: UInt8.self)
            for x in 0..<width {
                let sx = min(x * w / width, w - 1)
                let sample: Float
                if format == kCVPixelFormatType_OneComponent8 {
                    sample = Float(row[sx]) / 255.0
                } else {
                    let alpha = Float(row[sx * 4 + 3]) / 255.0
                    // If alpha is unused, fall back to luminance.
                    sample = alpha > 0.01 ? alpha : Float(row[sx * 4]) / 255.0
                }
                out[y * width + x] = sample
            }
        }
        return out
    }

    private static func computeNormals(positions: [SIMD3<Float>], indices: [UInt32]) -> [SIMD3<Float>] {
        var normals = [SIMD3<Float>](repeating: .zero, count: positions.count)
        var i = 0
        while i + 2 < indices.count {
            let ia = Int(indices[i])
            let ib = Int(indices[i + 1])
            let ic = Int(indices[i + 2])
            let a = positions[ia]
            let b = positions[ib]
            let c = positions[ic]
            let n = simd_normalize(simd_cross(b - a, c - a))
            normals[ia] += n
            normals[ib] += n
            normals[ic] += n
            i += 3
        }
        return normals.map { simd_length($0) > 0 ? simd_normalize($0) : SIMD3<Float>(0, 0, 1) }
    }
}
