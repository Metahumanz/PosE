#!/bin/zsh
# 在 macOS 宿主上编译并运行真实图片/视频姿态识别算法验证（复用生产源码）。
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=/tmp/posture_verify_pose_pipeline
swiftc -O -parse-as-library \
  Posture/Domain/PoseFrame.swift \
  Posture/Domain/PostureClassifier.swift \
  Posture/Features/PostureMonitor/PoseDetection.swift \
  Posture/Features/PostureMonitor/VideoPoseProcessor.swift \
  Scripts/verify_pose_pipeline.swift \
  -o "$OUT"

"$OUT" \
  PostureTests/Fixtures/standard_012.jpg \
  PostureTests/Fixtures/forwardhead_010.jpg \
  PostureTests/Fixtures/posture_demo.mp4
