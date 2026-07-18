# Snap3D

iPhone 端侧「单张照片 → 3D 模型」App。拍摄或选图后，**所有计算与渲染都在设备上完成**，不依赖云端 API。

## 灵感来源

| 项目 | 启发 |
|------|------|
| [Apple Depth Anything V2 · Core ML](https://huggingface.co/apple/coreml-depth-anything-v2-small) | 官方小体积单目深度模型，Neural Engine 可跑 |
| [huggingface/coreml-examples](https://github.com/huggingface/coreml-examples/tree/main/depth-anything-example) | Core ML 推理与像素缓冲用法 |
| [TripoSR-iOS (ONNX)](https://huggingface.co/jc-builds/triposr-ios) | 本机预处理：Vision 抠主体、灰底、居中裁切 |
| [TripoSR](https://github.com/VAST-AI-Research/TripoSR) / [TRELLIS](https://github.com/microsoft/TRELLIS) | 单图重建产品形态（完整 feed-forward 网格后续可换入） |
| [ObjectCraft](https://github.com/selter2001/ObjectCraft) | RealityKit 预览 / 导出交互参考（其主路径是多视角 Object Capture） |

## 本机流水线

```
照片
  → Core Image 方向校正 / 缩放
  → Vision VNGenerateForegroundInstanceMaskRequest（主体分割）
  → 灰底 + 居中构图（对齐 feed-forward 模型习惯）
  → Depth Anything V2 Core ML（Neural Engine）
  → 深度反投影 → 带纹理三角网格
  → RealityKit 轨道预览
  → 可选导出 USDZ（SceneKit write）
```

未下载 Core ML 权重时，会回退到**本机启发式深度**（仍不上云），方便先跑通 UI；装好模型后自动走 AI 深度。

## 环境要求

- Mac + Xcode 16+
- [XcodeGen](https://github.com/yonaskolb/XcodeGen)
- iPhone（建议 Pro / Pro Max：Neural Engine 更快；有 LiDAR 可后续做深度融合增强）
- iOS 17.0+

## 快速开始

```bash
cd snap3d
chmod +x Scripts/download-model.sh
./Scripts/download-model.sh          # ~50MB，拉取 Apple Core ML 包
brew install xcodegen                # 若尚未安装
xcodegen generate
open Snap3D.xcodeproj
```

在 Xcode 里选真机（或模拟器）、设置 Signing Team，Run。

## 目录

```
snap3d/
  App/                 SwiftUI 入口与主界面
  Sources/
    Capture/           相机 / 相册
    Pipeline/          分割 · 深度 · 编排
    Mesh/              深度 → 网格
    Viewer/            RealityKit 预览
    Export/            USDZ
    Support/           设备能力 · 图像工具
  Resources/Models/    Core ML（git 忽略，需脚本下载）
  Scripts/             download-model.sh
  project.yml          XcodeGen
```

## 设计取舍（为什么不是整颗 TripoSR）

- TripoSR 全量 ONNX ≈ **1.6GB**，体积与内存对 App Store / 首装不友好。
- Depth Anything V2 Small F16 ≈ **50MB**，官方 Core ML，路径成熟。
- 当前产出是「纹理浮雕式」可旋转网格，观感惊艳度取决于主体照片质量。
- 下一步可插拔更强解码器（量化 TripoSR / 移动端 Gaussian），接口已按 `DepthEstimator` + `DepthMeshBuilder` 拆开。

## 与 Clearly 的关系

本目录是**独立实验产品**，不是 Clearly markdown 编辑器的功能。可随时拆成单独 Git 仓库。

## License

App 代码：MIT（本目录）。  
Depth Anything V2 Core ML：遵循 [Apple / 原模型许可](https://huggingface.co/apple/coreml-depth-anything-v2-small)。
