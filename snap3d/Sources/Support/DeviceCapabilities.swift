import Foundation
import UIKit
import ARKit

enum DeviceCapabilities {
    static var current: DeviceCapabilities { DeviceCapabilities() }

    let hasLiDAR: Bool
    let hasDepthModel: Bool
    let chipDescription: String

    init() {
        self.hasLiDAR = ARWorldTrackingConfiguration.supportsSceneReconstruction(.mesh)
        self.hasDepthModel = DepthModelLocator.modelURL() != nil
        self.chipDescription = UIDevice.current.name
    }
}

enum DepthModelLocator {
    /// Prefer Apple's official Core ML package name from
    /// https://huggingface.co/apple/coreml-depth-anything-v2-small
    static let candidateNames = [
        "DepthAnythingV2SmallF16",
        "DepthAnythingV2SmallF16INT8",
        "DepthAnythingV2SmallF16P8"
    ]

    static func modelURL() -> URL? {
        for name in candidateNames {
            if let url = Bundle.main.url(forResource: name, withExtension: "mlmodelc") {
                return url
            }
            if let url = Bundle.main.url(forResource: name, withExtension: "mlpackage") {
                return url
            }
            // Folder-style mlpackage copied as a directory resource
            if let root = Bundle.main.resourceURL?
                .appendingPathComponent("Models", isDirectory: true)
                .appendingPathComponent("\(name).mlpackage", isDirectory: true),
               FileManager.default.fileExists(atPath: root.path) {
                return root
            }
        }
        return nil
    }
}
