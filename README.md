# fxbx-chat

`fxbx serve` 로 띄운 언어 모델(Qwen4 등)을 브라우저 채팅으로 쓰는 예제.
스트리밍 답변, 생각 과정, `SKILL.md` 스킬, 명령 승인, 외부 도구(MCP: 파일·웹 브라우저·3D), 긴 대화 요약.

화면은 [deepseek-ai/chat-demo](https://github.com/deepseek-ai/chat-demo)(MIT)를 고친 것이며 DeepSeek 공식 제품이 아니다.

```
내 PC 브라우저 ──SSH 터널──▶ bridge.py (8090) ──▶ fxbx serve (8009) ──▶ Furiosa NPU
                               └ 스킬, MCP 도구, 대화 요약
```

## 필요한 것
Furiosa RNGD NPU와 드라이버가 있는 Linux 서버, conda, git, curl. 내 PC에는 SSH와 브라우저.

## 설치와 실행 (NPU 서버)

```bash
git clone https://github.com/smallstep-zzz/fxbx-chat
```

```bash
cd fxbx-chat && ./install.sh
```

```bash
./run.sh
```

도구까지 쓰려면 `./install.sh --tools`. 처음 실행은 모델에 필요한 SDK 패키지(torch, furiosa-torch 등)를 conda 환경에 설치하고 모델을 내려받아 적재하느라 시간이 걸린다. 진행 상황은 `tail -f serve.log` 로 본다.

기본 NPU가 사용 중이면 오류가 나온다. `furiosa-smi status` 로 빈 NPU 번호를 확인해 `NPU=<번호> ./run.sh` 로 실행한다.

## 접속 (내 PC)

```bash
ssh -N -L 8090:127.0.0.1:8090 <서버>
```

http://127.0.0.1:8090 을 열고, `run.sh` 가 출력한 **접속 키**를 API Key 칸에 넣고 Enter 를 누른다.
`connect.sh` 를 내 PC에 받아 `./connect.sh <서버>` 로 실행과 터널을 한 번에 할 수도 있다. 서버의 홈이 아닌 곳에 받았으면 `./connect.sh <서버> <폴더 경로>`.

## ⚠️ 보안
- 승인한 명령과 도구는 `run.sh` 를 실행한 계정의 권한으로 돈다. root 로 실행하지 않는 것을 권장한다.
- `y` 를 입력하기 전에 내용을 읽는다. 설치한 스킬의 지시는 모델이 따른다.
- 서버는 `127.0.0.1` 에만 연다. 외부에 공개하지 않는다.
- `AUTO_APPROVE=1` 을 주면 파일·브라우저·3D 도구를 `y` 없이 실행한다(기본은 꺼짐). 웹 페이지 속 지시에 모델이 속으면 작업 폴더의 파일 삭제 같은 일도 바로 실행될 수 있다. 셸 명령과 스킬 설치는 계속 묻는다.
- 브라우저 도구는 페이지를 승인 없이 연다. 페이지 속 지시에 모델이 속으면 작업 폴더나 대화 내용이 밖으로 나갈 수 있다.

## 설정
`chat.env.example` 을 `chat.env` 로 복사해 고치거나 환경 변수를 준다. 예: `NPU=0 ./run.sh` (번호는 내 서버의 `furiosa-smi status` 를 보고 고른다), `MODEL=... ./run.sh`.
이미 떠 있는 모델 서버를 쓰려면 `MODEL_URL=http://127.0.0.1:8000 ./run.sh`.

## 스킬과 도구
- `skills/<이름>/SKILL.md` 를 넣거나, 채팅에 `https://github.com/owner/repo 스킬 설치해줘` 라고 쓴다.
- 명령 실행 `RUN`, 스킬 설치, `mcp.json` 의 `ask` 도구는 `y` 를 받는다. `auto` 도구와 스킬 파일 읽기는 바로 한다.
- `mcp.json` 에 MCP 서버를 추가하면 도구가 늘어난다. 작업 폴더 `workspace/` 에 생긴 이미지는 채팅에 표시된다.

## 한계
- 파일 첨부, Search 버튼, 음성, 이어쓰기는 동작하지 않는다. 모델은 이미지를 보지 못한다.
- 입력 처리가 초당 수백 토큰이라 긴 대화의 첫 요약은 몇 분 걸릴 수 있다.

AI 에이전트에게 지시해 직접 만들려면 [PROMPTS.md](PROMPTS.md), 구조 설명은 [GUIDE.md](GUIDE.md). 테스트(NPU 불필요, `install.sh` 를 마친 서버에서): `conda activate fxbx-chat && python test_bridge.py`.

## 라이선스
[Apache-2.0](LICENSE). `ui/` 는 chat-demo 를 빌드한 것으로 [MIT](LICENSE-chat-demo) 를 따른다.
