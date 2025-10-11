#!/usr/bin/env bash
# Wrapper: run pod install then apply SDWebImage typeof -> __typeof__ patch
# Usage: cd ios && ./scripts/pod_install_and_patch.sh

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

echo "📦 Running pod install..."
cd "$ROOT_DIR"
pod install --repo-update

echo "🛠 Running SDWebImage patch script..."
ruby "$SCRIPT_DIR/patch_sdwebimage.rb"

echo "✅ pod install + patch completed."

