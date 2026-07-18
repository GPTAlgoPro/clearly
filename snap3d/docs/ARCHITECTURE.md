# Architecture

## Goals

1. Single RGB image in → interactive 3D mesh out.
2. Zero network dependency for the reconstruction path.
3. Prefer Apple frameworks (Vision, Core ML, RealityKit, SceneKit).

## Modules

```
ReconstructionSession (UI state)
        │
        ▼
ReconstructionPipeline
   ├─ ImagePreprocessor      CI / Metal resize + orientation
   ├─ SubjectIsolator        Vision foreground mask + TripoSR-style framing
   ├─ DepthEstimator         Core ML Depth Anything V2 (fallback heuristic)
   └─ DepthMeshBuilder       Back-project depth → MeshResource + ExportGeometry
        │
        ├─ ModelOrbitView    RealityKit RealityView
        └─ USDZExporter      SceneKit scene.write(.usdz)
```

## Pro Max leverage (roadmap)

| Capability | Use |
|------------|-----|
| Neural Engine | Core ML depth / future TripoSR decoder |
| LiDAR | Fuse `sceneDepth` when capturing via ARSession for metric scale |
| Multi-cam | Higher-res texture pass |

## Swapping in a stronger 3D prior

`DepthEstimator` is the seam. A future `TripoSREstimator` can emit a denser mesh or volume; `DepthMeshBuilder` can be bypassed if the model already outputs triangles.
