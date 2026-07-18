import SwiftUI
import PhotosUI

/// Root screen: pick / shoot a photo → on-device reconstruct → orbit the mesh.
struct ContentView: View {
    @StateObject private var session = ReconstructionSession()
    @State private var pickerItem: PhotosPickerItem?
    @State private var showCamera = false

    var body: some View {
        NavigationStack {
            ZStack {
                background

                switch session.phase {
                case .idle:
                    idlePane
                case .running(let step, let progress):
                    progressPane(step: step, progress: progress)
                case .ready(let model):
                    ModelOrbitView(model: model)
                        .ignoresSafeArea(edges: .bottom)
                case .failed(let message):
                    failedPane(message)
                }
            }
            .navigationTitle("Snap3D")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
            .sheet(isPresented: $showCamera) {
                CameraCaptureView { image in
                    showCamera = false
                    Task { await session.reconstruct(from: image) }
                }
            }
            .onChange(of: pickerItem) { _, item in
                guard let item else { return }
                Task {
                    if let data = try? await item.loadTransferable(type: Data.self),
                       let image = UIImage(data: data) {
                        await session.reconstruct(from: image)
                    }
                    pickerItem = nil
                }
            }
        }
    }

    private var background: some View {
        LinearGradient(
            colors: [
                Color(red: 0.05, green: 0.08, blue: 0.10),
                Color(red: 0.08, green: 0.14, blue: 0.16)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    private var idlePane: some View {
        VStack(spacing: 28) {
            Spacer()
            VStack(spacing: 12) {
                Image(systemName: "cube.transparent")
                    .font(.system(size: 56, weight: .light))
                    .foregroundStyle(.teal)
                Text("单张照片 · 本机 3D")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.white)
                Text("全程在 iPhone 上完成：主体分割 → AI 深度 → 网格重建 → RealityKit 渲染。不上传云端。")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.72))
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }

            capabilityChips
            Spacer()

            HStack(spacing: 14) {
                PhotosPicker(selection: $pickerItem, matching: .images) {
                    Label("从相册选", systemImage: "photo.on.rectangle")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle())

                Button {
                    showCamera = true
                } label: {
                    Label("拍摄", systemImage: "camera.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButtonStyle(filled: false))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 28)
        }
    }

    private var capabilityChips: some View {
        let caps = DeviceCapabilities.current
        return VStack(alignment: .leading, spacing: 8) {
            chip("Neural Engine / Core ML", ok: true)
            chip("Vision 主体分割", ok: true)
            chip("LiDAR（可选增强）", ok: caps.hasLiDAR)
            chip(
                caps.hasDepthModel ? "Depth Anything 模型已就绪" : "未装模型 · 将用本机启发式深度",
                ok: caps.hasDepthModel
            )
        }
        .padding(16)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, 24)
    }

    private func chip(_ title: String, ok: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: ok ? "checkmark.circle.fill" : "exclamationmark.circle")
                .foregroundStyle(ok ? Color.teal : Color.orange)
            Text(title)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.white.opacity(0.9))
            Spacer()
        }
    }

    private func progressPane(step: ReconstructionStep, progress: Double) -> some View {
        VStack(spacing: 18) {
            ProgressView(value: progress)
                .tint(.teal)
                .padding(.horizontal, 40)
            Text(step.title)
                .font(.headline)
                .foregroundStyle(.white)
            Text(step.detail)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.65))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 36)
        }
    }

    private func failedPane(_ message: String) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "xmark.octagon")
                .font(.largeTitle)
                .foregroundStyle(.orange)
            Text(message)
                .font(.body)
                .foregroundStyle(.white.opacity(0.85))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
            Button("重试") { session.reset() }
                .buttonStyle(PrimaryButtonStyle())
                .padding(.horizontal, 80)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if case .ready = session.phase {
            ToolbarItem(placement: .topBarLeading) {
                Button("新照片") { session.reset() }
            }
            ToolbarItem(placement: .topBarTrailing) {
                if let url = session.exportedUSDZ {
                    ShareLink(item: url) {
                        Image(systemName: "square.and.arrow.up")
                    }
                } else {
                    Button {
                        Task { await session.exportUSDZ() }
                    } label: {
                        Image(systemName: "square.and.arrow.down")
                    }
                }
            }
        }
    }
}

private struct PrimaryButtonStyle: ButtonStyle {
    var filled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .padding(.vertical, 14)
            .foregroundStyle(filled ? Color.black : Color.teal)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(filled ? Color.teal : Color.teal.opacity(0.15))
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}
