# fxbx 모델로 채팅 앱 만들기

`fxbx serve` 는 OpenAI 호환 API(`/v1/chat/completions`)를 연다. 화면, 스킬, 도구는 그 앞에 작은 서버 하나를 두면 붙일 수 있다.

## 1. 모델 호출
```python
import json
from urllib.request import Request, urlopen
body = {'messages': [{'role': 'user', 'content': '2+2?'}], 'stream': True}
with urlopen(Request('http://127.0.0.1:8009/v1/chat/completions', json.dumps(body).encode(),
                     {'Content-Type': 'application/json'})) as response:
    for line in response:
        print(line.decode(), end='')
```
`delta.reasoning_content` 는 생각 과정, `delta.content` 는 답변이다. `enable_thinking: false` 로 생각을 끈다.

## 2. 화면 붙이기 (`bridge.py`: `Handler`, `to_openai`, `sse_events`)
chat-demo 는 Anthropic 형식을 쓰므로 중계 서버가 OpenAI 형식으로 바꾼다. 화면 수정은 `chat-demo.patch` 뿐이다
(API 주소를 같은 서버로, 탭 제목, 작업 폴더 이미지 표시). 원본 커밋은 `cdf9617`.

화면을 다시 빌드할 때:
```bash
git clone https://github.com/deepseek-ai/chat-demo && cd chat-demo && git checkout cdf9617 && git apply ../chat-demo.patch && pnpm install && pnpm build && rm -rf ../ui && cp -r dist ../ui
```

## 3. 스킬 (`Bridge.reply`)
`SKILL.md` 의 이름과 설명만 시스템 지시에 넣고, 모델이 `LOAD_SKILL: 이름` 을 내면 본문을 넣어 다시 부른다.
명령은 `RUN:` 으로 받아 화면에 보여주고 `y` 일 때만 실행한다. 승인 대기 명령은 서버만 보관한다.

## 4. 외부 도구 (`mcp_tools.py`)
MCP 서버의 `tools/list` 를 OpenAI `tools` 로 넘기고, `tool_calls` 가 오면 `tools/call` 한 결과를 `role: tool` 로 돌려준다.
도구 설명도 입력 토큰이므로 `mcp.json` 에서 필요한 것만 고른다.

## 5. 긴 대화 (`Bridge.compact`)
한도에 가까워지면 앞부분을 모델이 요약하고 최근 대화만 원문으로 보낸다. 앞부분이 같으면 KV 캐시가 재사용된다.
