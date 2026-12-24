#!/usr/bin/env bash
# NPU 서버에서 실행: 모델 서버가 없으면 띄우고 채팅 UI를 실행한다. Ctrl-C 로 둘 다 종료.
# 설정은 chat.env (chat.env.example 참고) 또는 환경 변수.
set -euo pipefail
cd "$(dirname "$0")"
if [ -f chat.env ]; then source chat.env; fi
export AUTO_APPROVE="${AUTO_APPROVE:-}"
: "${NPU:=}" "${MODEL_URL:=}"
: "${MODEL:=Qwen/Qwen4-35B-A3B@ctx96k-0.3}" "${MODEL_PORT:=8009}" "${UI_PORT:=8090}"
: "${CONDA_SH:=$(conda info --base 2>/dev/null || echo "$HOME/miniconda3")/etc/profile.d/conda.sh}" "${CONDA_ENV:=fxbx-chat}"
set +u; source "$CONDA_SH"; conda activate "$CONDA_ENV"; set -u

url=${MODEL_URL:-http://127.0.0.1:$MODEL_PORT}
if [ -z "$MODEL_URL" ]; then
  if curl -sf -m3 "$url/v1/models" >/dev/null; then
    [ -z "$NPU" ] || echo "주의: $url 모델 서버가 이미 실행 중이라 NPU=$NPU 설정은 적용되지 않습니다. 먼저 종료하세요."
  else
    echo "모델 서버를 시작합니다. 처음에는 오래 걸립니다 (진행 상황: $PWD/serve.log)"
    # 모델에 필요한 SDK 패키지가 없으면 fxbx 가 이 conda 환경에 설치한다 (터미널에서 물을 수 없어 미리 동의)
    FXBX_ASSUME_YES=1 fxbx serve "$MODEL" --port "$MODEL_PORT" ${NPU:+--device "$NPU"} > serve.log 2>&1 &
    server=$!
    trap 'kill $server 2>/dev/null' EXIT
    until curl -s -m3 "$url/v1/models" | grep -q '"loaded": *true'; do
      # 적재에 실패해도 fxbx serve 는 종료하지 않으므로 상태를 따로 본다
      if ! kill -0 $server 2>/dev/null || curl -s -m3 "$url/manager/status" | grep -q '"phase": *"error"'; then
        tail -20 serve.log; exit 1
      fi
      sleep 3
    done
  fi
fi
# 접속 키: 처음 실행할 때 만들어 chat.key 에 둔다. 화면의 API Key 칸에 넣는다.
if [ -z "${CHAT_KEY:-}" ]; then
  [ -s chat.key ] || (umask 077; python -c 'import secrets; print(secrets.token_urlsafe(12))' > chat.key)
  CHAT_KEY=$(cat chat.key)
fi
export CHAT_KEY
echo "접속 키(API Key 칸에 입력): $CHAT_KEY"
python bridge.py --url "$url" --port "$UI_PORT" "$@"
