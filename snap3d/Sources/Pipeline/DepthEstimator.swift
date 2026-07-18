import Foundation
import CoreML
import CoreImage
import CoreVideo

struct DepthMap {
    let width: Int
    let height: Int
    /// Relative depth, normalized roughly to 0...1 (near → far depends on model).
    let values: [Float]

    func value(x: Int, y: Int) -> Float {
        values[y * width + x]
    }
}

/// Monocular depth on-device via Apple's Depth Anything V2 Core ML package.
/// Reference: https://huggingface.co/apple/coreml-depth-anything-v2-small
/// Sample app: https://github.com/huggingface/coreml-examples/tree/main/depth-anything-example
actor DepthEstimator {
    static let shared = DepthEstimator()

    private var model: MLModel?
    private let targetSize = CGSize(width: 518, height: 392)

    func estimateDepth(image: CIImage, context: CIContext) async throws -> DepthMap {
        if let ml = try? loadModelIfNeeded() {
            return try coreMLDepth(model: ml, image: image, context: context)
        }
        // Dev / first-run fallback so the UI pipeline is exercisable before the
        // Core ML package is downloaded. Still 100% on-device.
        return try heuristicDepth(image: image, context: context)
    }

    private func coreMLDepth(model ml: MLModel, image: CIImage, context: CIContext) throws -> DepthMap {
        let resized = image.resized(to: targetSize)
        guard let inputBuffer = context.makePixelBuffer(resized, pixelFormat: kCVPixelFormatType_32ARGB)
                ?? context.makePixelBuffer(resized, pixelFormat: kCVPixelFormatType_32BGRA) else {
            throw PipelineError.depthFailed
        }

        let inputName = ml.modelDescription.inputDescriptionsByName.keys.first ?? "image"
        let provider = try MLDictionaryFeatureProvider(dictionary: [inputName: MLFeatureValue(pixelBuffer: inputBuffer)])
        let out = try ml.prediction(from: provider)

        guard let depthBuffer = firstPixelBuffer(from: out) else {
            throw PipelineError.depthFailed
        }

        let map = PixelBufferReader.floatDepthMap(from: depthBuffer)
        return DepthMap(width: map.width, height: map.height, values: Self.normalize(map.values))
    }

    /// Cheap on-device stand-in: center-weighted luminance relief.
    private func heuristicDepth(image: CIImage, context: CIContext) throws -> DepthMap {
        let size = CGSize(width: 256, height: 256)
        let resized = image.resized(to: size)
        guard let pb = context.makePixelBuffer(resized) else { throw PipelineError.depthFailed }
        let raw = PixelBufferReader.floatDepthMap(from: pb)
        var values = raw.values
        let w = raw.width
        let h = raw.height
        let cx = Float(w - 1) / 2
        let cy = Float(h - 1) / 2
        let maxR = sqrt(cx * cx + cy * cy)
        for y in 0..<h {
            for x in 0..<w {
                let i = y * w + x
                let dx = Float(x) - cx
                let dy = Float(y) - cy
                let radial = sqrt(dx * dx + dy * dy) / maxR
                // Brighter + more central → nearer.
                values[i] = (1.0 - values[i]) * 0.55 + radial * 0.45
            }
        }
        return DepthMap(width: w, height: h, values: Self.normalize(values))
    }

    private func loadModelIfNeeded() throws -> MLModel {
        if let model { return model }
        guard let url = DepthModelLocator.modelURL() else {
            throw PipelineError.modelMissing
        }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        let loaded = try MLModel(contentsOf: url, configuration: config)
        model = loaded
        return loaded
    }

    private func firstPixelBuffer(from provider: MLFeatureProvider) -> CVPixelBuffer? {
        for name in provider.featureNames {
            if let pb = provider.featureValue(for: name)?.imageBufferValue {
                return pb
            }
        }
        return nil
    }

    private static func normalize(_ values: [Float]) -> [Float] {
        guard let minV = values.min(), let maxV = values.max(), maxV > minV else {
            return values
        }
        return values.map { ($0 - minV) / (maxV - minV) }
    }
}
