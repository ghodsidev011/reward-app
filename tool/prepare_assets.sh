#!/usr/bin/env bash
# آماده‌سازی دارایی‌های تولیدی قبل از analyze/test/build.
# فونت وزیرمتن از مخزن رسمی سازنده دانلود می‌شود و لوگو و آیکون‌های اندروید ساخته می‌شوند.
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p assets/fonts assets/images
for weight in Regular Medium SemiBold Bold Black; do
  curl -fsSL "https://raw.githubusercontent.com/rastikerdar/vazirmatn/master/fonts/ttf/Vazirmatn-${weight}.ttf" \
    -o "assets/fonts/Vazirmatn-${weight}.ttf"
done

python3 tool/generate_logo.py assets/images/logo.png
dart run flutter_launcher_icons
echo "assets are ready."
