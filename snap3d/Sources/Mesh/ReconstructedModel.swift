import Foundation
import RealityKit
import UIKit

struct ReconstructedModel: Equatable {
    let meshResource: MeshResource
    let texture: TextureResource?
    let previewImage: UIImage
    let vertexCount: Int
    let triangleCount: Int
    let exportGeometry: ExportGeometry

    init(mesh: BuiltMesh, previewImage: UIImage, sourceSize _: CGSize) {
        self.meshResource = mesh.resource
        self.texture = mesh.texture
        self.previewImage = previewImage
        self.vertexCount = mesh.vertexCount
        self.triangleCount = mesh.triangleCount
        self.exportGeometry = mesh.exportGeometry
    }

    static func == (lhs: ReconstructedModel, rhs: ReconstructedModel) -> Bool {
        lhs.vertexCount == rhs.vertexCount
            && lhs.triangleCount == rhs.triangleCount
    }
}
