#!/usr/bin/env bash
# NPU 서버에서 한 번 실행. 기본: 채팅+스킬.  --tools: 파일·브라우저·3D 도구까지 (약 1.3GB)
set -euo pipefail
cd "$(dirname "$0")"
: "${CONDA_SH:=$(conda info --base 2>/dev/null || echo "$HOME/miniconda3")/etc/profile.d/conda.sh}" "${CONDA_ENV:=fxbx-chat}"
set +u; source "$CONDA_SH"; set -u
conda env list | awk '{print $1}' | grep -qx "$CONDA_ENV" || conda create -y -n "$CONDA_ENV" python=3.11
set +u; conda activate "$CONDA_ENV"; set -u
python -m pip install --upgrade fxbx

if [ "${1:-}" = --tools ]; then
  conda install -y -n "$CONDA_ENV" 'nodejs>=22'
  npm i -g @modelcontextprotocol/server-filesystem@2.5.0 @playwright/mcp@0.0.88 sculta-3d@0.4.7
  node "$(npm root -g)/@playwright/mcp/node_modules/playwright/cli.js" install chromium
  # 시스템 패키지를 건드리지 않고 브라우저 라이브러리와 한글 글꼴을 이 폴더에만 설치한다
  [ -d browser-libs ] || conda create -y -p "$PWD/browser-libs" -c conda-forge --override-channels \
    nss nspr atk at-spi2-atk at-spi2-core xorg-libxcomposite xorg-libxdamage xorg-libxfixes xorg-libxrandr \
    xorg-libx11 xorg-libxext xorg-libxcb libxkbcommon alsa-lib fontconfig libcups cairo pango libdrm libgbm \
    libexpat dbus font-ttf-noto-cjk
  printf '<?xml version="1.0"?>\n<fontconfig><dir>%s</dir><cachedir>%s</cachedir></fontconfig>\n' \
    "$PWD/browser-libs/fonts" "$PWD/browser-libs/font-cache" > browser-libs/fonts.conf
fi
echo "설치 완료. ./run.sh 로 실행하세요."
