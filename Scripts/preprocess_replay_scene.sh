#!/bin/zsh
# 在 macOS 宿主上编译并运行场景回放预处理（复用生产 Vision/VideoPoseProcessor 源码）。
# 输出 JSON 仅含时间戳与关键点，不包含分类结果。
set -euo pipefail
cd "$(dirname "$0")/.."

OUT=/tmp/posture_preprocess_replay_scene
swiftc -O -parse-as-library \
  Posture/Domain/PoseFrame.swift \
  Posture/Features/PostureMonitor/PoseDetection.swift \
  Posture/Features/PostureMonitor/VideoPoseProcessor.swift \
  Scripts/preprocess_replay_scene.swift \
  -o "$OUT"

"$OUT" "$@"
