#!/usr/bin/env bash
# 내 PC에서 실행: ./connect.sh [ssh 서버 이름] [서버의 chat 폴더]
#   예) ./connect.sh my-npu-server        NPU=<번호> ./connect.sh my-npu-server fxbx-chat
# 채팅이 이미 떠 있으면 터널만 열고, 아니면 서버에서 run.sh 까지 실행한다.
set -euo pipefail
host=${1:?사용법: ./connect.sh <ssh 서버 이름> [서버의 폴더]}
dir=${2:-fxbx-chat}
port=${UI_PORT:-8090}
tunnel=(-o ExitOnForwardFailure=yes -L "$port:127.0.0.1:$port")
echo "브라우저에서 http://127.0.0.1:$port 를 여세요 (처음 실행은 모델 적재를 기다려야 합니다)"
# 키 없이 물으면 401 이 오므로, 응답이 있는지만 본다
if ssh "$host" "curl -s -m3 -o /dev/null http://127.0.0.1:$port/"; then
  exec ssh -N "${tunnel[@]}" "$host"
fi
exec ssh -t "${tunnel[@]}" "$host" "UI_PORT=$port ${NPU:+NPU=$NPU} $dir/run.sh"
