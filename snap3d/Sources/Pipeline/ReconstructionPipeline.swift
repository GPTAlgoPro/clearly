import Foundation
import UIKit
import CoreImage

/// End-to-end on-device pipeline inspired by:
/// - TripoSR-iOS preprocessing (subject isolation + gray backdrop + center crop)
/// - Apple Depth Anything V2 Core ML (monocular depth)
/// - Classic depth → textured mesh back-projection
struct ReconstructionPipeline {
    private let context = CIContext(options: [.useSoftwareRenderer: false])

    func run(
        image: UIImage,
        onProgress: @escaping (ReconstructionStep, Double) -> Void
    ) async throws -> ReconstructedModel {
        onProgress(.preprocess, 0.08)
        let prepared = try ImagePreprocessor.prepare(image, context: context)

        onProgress(.isolateSubject, 0.22)
        let isolated = try await SubjectIsolator.isolate(prepared, context: context)

        onProgress(.estimateDepth, 0.45)
        let depth = try await DepthEstimator.shared.estimateDepth(
            image: isolated.modelInput,
            context: context
        )

        onProgress(.buildMesh, 0.72)
        let mesh = try DepthMeshBuilder.build(
            colorImage: isolated.colorForTexture,
            depth: depth,
            mask: isolated.mask,
            context: context
        )

        onProgress(.exportPreview, 0.92)
        return ReconstructedModel(
            mesh: mesh,
            previewImage: isolated.previewUIImage,
            sourceSize: isolated.colorForTexture.extent.size
        )
    }
}

struct PreparedImage {
    let ciImage: CIImage
    let orientation: UIImage.Orientation
}

enum ImagePreprocessor {
    /// Max edge for mesh texturing / depth alignment. Keeps memory bounded on device.
    static let workingMaxEdge: CGFloat = 768

    static func prepare(_ image: UIImage, context: CIContext) throws -> CIImage {
        guard let cg = image.cgImage else {
            throw PipelineError.invalidImage
        }
        var ci = CIImage(cgImage: cg)
        ci = ci.applyingUIImageOrientation(image.imageOrientation)

        let maxEdge = max(ci.extent.width, ci.extent.height)
        if maxEdge > workingMaxEdge {
            let scale = workingMaxEdge / maxEdge
            let size = CGSize(width: ci.extent.width * scale, height: ci.extent.height * scale)
            ci = ci.resized(to: size)
        }
        return ci
    }
}

enum PipelineError: LocalizedError {
    case invalidImage
    case subjectNotFound
    case depthFailed
    case meshFailed(String)
    case modelMissing

    var errorDescription: String? {
        switch self {
        case .invalidImage: return "无法读取这张图片。"
        case .subjectNotFound: return "没有检测到清晰主体，请换一张主体更突出的照片。"
        case .depthFailed: return "深度估计失败。请确认已运行 Scripts/download-model.sh 并重新编译。"
        case .meshFailed(let reason): return "网格重建失败：\(reason)"
        case .modelMissing:
            return "未找到 Depth Anything Core ML 模型。请在 Mac 上运行 Scripts/download-model.sh 后用 Xcode 重新编译。"
        }
    }
}
