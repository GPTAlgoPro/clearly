import SwiftUI
import RealityKit
import Combine

struct ModelOrbitView: View {
    let model: ReconstructedModel

    @State private var yaw: Float = 0.55
    @State private var pitch: Float = 0.18
    @State private var rootEntity: Entity = Entity()

    var body: some View {
        VStack(spacing: 0) {
            RealityView { content in
                let root = Entity()
                root.name = "snap3d.root"

                var material = UnlitMaterial()
                if let texture = model.texture {
                    material.color = .init(tint: .white, texture: .init(texture))
                } else {
                    material.color = .init(tint: .init(white: 0.9, alpha: 1.0))
                }

                let modelEntity = ModelEntity(mesh: model.meshResource, materials: [material])
                modelEntity.name = "snap3d.mesh"
                root.addChild(modelEntity)

                // Frame the mesh comfortably in view.
                root.position = [0, 0, -1.15]
                content.add(root)
                rootEntity = root
                applyOrientation()
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        yaw += Float(value.translation.width) * 0.0009
                        pitch += Float(value.translation.height) * 0.0009
                        pitch = min(max(pitch, -1.1), 1.1)
                        applyOrientation()
                    }
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            HStack(spacing: 16) {
                Image(uiImage: model.previewImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 4) {
                    Text("本机重建完成")
                        .font(.headline)
                        .foregroundStyle(.white)
                    Text("\(model.vertexCount) 顶点 · \(model.triangleCount) 三角面 · 拖动旋转")
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.65))
                }
                Spacer()
            }
            .padding(16)
            .background(.ultraThinMaterial)
        }
    }

    private func applyOrientation() {
        guard let mesh = rootEntity.findEntity(named: "snap3d.mesh") else { return }
        mesh.orientation =
            simd_quatf(angle: yaw, axis: [0, 1, 0]) *
            simd_quatf(angle: pitch, axis: [1, 0, 0])
    }
}
