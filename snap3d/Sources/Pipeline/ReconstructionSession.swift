import Foundation
import UIKit
import Combine

enum ReconstructionStep: Equatable {
    case preprocess
    case isolateSubject
    case estimateDepth
    case buildMesh
    case exportPreview

    var title: String {
        switch self {
        case .preprocess: return "预处理影像"
        case .isolateSubject: return "分割主体"
        case .estimateDepth: return "AI 深度估计"
        case .buildMesh: return "重建网格"
        case .exportPreview: return "准备预览"
        }
    }

    var detail: String {
        switch self {
        case .preprocess: return "校正方向并规范化尺寸（Core Image / Metal）"
        case .isolateSubject: return "Vision 前景实例遮罩，本机运行"
        case .estimateDepth: return "Depth Anything V2 · Core ML · Neural Engine"
        case .buildMesh: return "深度反投影生成带纹理网格"
        case .exportPreview: return "写入 RealityKit 可渲染资源"
        }
    }
}

enum ReconstructionPhase: Equatable {
    case idle
    case running(step: ReconstructionStep, progress: Double)
    case ready(ReconstructedModel)
    case failed(String)
}

@MainActor
final class ReconstructionSession: ObservableObject {
    @Published private(set) var phase: ReconstructionPhase = .idle
    @Published private(set) var exportedUSDZ: URL?

    private let pipeline = ReconstructionPipeline()

    func reset() {
        phase = .idle
        exportedUSDZ = nil
    }

    func reconstruct(from image: UIImage) async {
        exportedUSDZ = nil
        phase = .running(step: .preprocess, progress: 0.05)

        do {
            let model = try await pipeline.run(image: image) { [weak self] step, progress in
                Task { @MainActor in
                    self?.phase = .running(step: step, progress: progress)
                }
            }
            phase = .ready(model)
        } catch {
            phase = .failed(error.localizedDescription)
        }
    }

    func exportUSDZ() async {
        guard case .ready(let model) = phase else { return }
        do {
            exportedUSDZ = try USDZExporter.export(model: model)
        } catch {
            phase = .failed("导出失败：\(error.localizedDescription)")
        }
    }
}
