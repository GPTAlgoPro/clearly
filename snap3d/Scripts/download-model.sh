#!/usr/bin/env bash
# Downloads Apple's on-device Depth Anything V2 (small, F16) Core ML package.
# Source: https://huggingface.co/apple/coreml-depth-anything-v2-small
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DEST="$ROOT/Resources/Models"
mkdir -p "$DEST"

if command -v huggingface-cli >/dev/null 2>&1; then
  HF=huggingface-cli
elif command -v hf >/dev/null 2>&1; then
  HF=hf
else
  python3 -m pip install -q "huggingface_hub[cli]"
  HF="python3 -m huggingface_hub.commands.huggingface_cli"
fi

echo "→ Downloading DepthAnythingV2SmallF16.mlpackage into $DEST"
$HF download \
  apple/coreml-depth-anything-v2-small \
  --include "DepthAnythingV2SmallF16.mlpackage/*" \
  --local-dir "$DEST"

echo "✓ Model ready at $DEST/DepthAnythingV2SmallF16.mlpackage"
echo "  Next: cd snap3d && xcodegen generate && open Snap3D.xcodeproj"
