"""mcp.json에 적은 MCP 서버를 stdio로 띄우고 도구를 부른다 (표준 라이브러리만 사용)."""
import base64
import json
import os
import queue
import subprocess
import threading
import time
from pathlib import Path

IMAGE_TYPES = {'.png': 'image/png', '.jpg': 'image/jpeg', '.jpeg': 'image/jpeg', '.gif': 'image/gif',
               '.webp': 'image/webp', '.svg': 'image/svg+xml'}
TIMEOUT = 120


class Server:
    def __init__(self, command, env, cwd, log):
        self.process = subprocess.Popen(command, cwd=cwd, env={**os.environ, **env}, stdin=subprocess.PIPE,
                                        stdout=subprocess.PIPE, stderr=log, text=True, encoding='utf-8')
        self.lines, self.lock, self.last = queue.Queue(), threading.Lock(), 0
        threading.Thread(target=self._read, daemon=True).start()
        self.request('initialize', {'protocolVersion': '2025-06-18', 'capabilities': {},
                                    'clientInfo': {'name': 'npu-chat', 'version': '1'}})
        self._send({'method': 'notifications/initialized'})

    def _read(self):
        for line in self.process.stdout:
            self.lines.put(line)
        self.lines.put(None)

    def _send(self, message):
        self.process.stdin.write(json.dumps({'jsonrpc': '2.0', **message}) + '\n')
        self.process.stdin.flush()

    def request(self, method, params):
        with self.lock:
            self.last += 1
            self._send({'id': self.last, 'method': method, 'params': params})
            deadline = time.monotonic() + TIMEOUT
            while True:
                try:
                    line = self.lines.get(timeout=max(0, deadline - time.monotonic()))
                except queue.Empty:
                    raise RuntimeError(f'MCP 응답 시간 초과: {method}') from None
                if line is None:
                    self.lines.put(None)
                    raise RuntimeError('MCP 서버가 종료되었습니다.')
                message = json.loads(line)
                if 'method' in message:
                    if 'id' in message:  # 서버가 보낸 요청은 지원하지 않는다
                        self._send({'id': message['id'], 'error': {'code': -32601, 'message': 'not supported'}})
                elif message.get('id') == self.last:
                    if 'error' in message:
                        raise RuntimeError(message['error'].get('message', 'MCP error'))
                    return message['result']


class Tools:
    """설정의 auto/ask에 적힌 도구만 모델에게 보여준다. ask는 사용자 승인이 필요하다."""

    def __init__(self, config, workspace, here, log_dir):
        self.workspace = Path(workspace).resolve()
        self.workspace.mkdir(exist_ok=True)
        self.schemas, self.owner = [], {}
        fill = lambda text: text.replace('{workspace}', str(self.workspace)).replace('{here}', str(here))
        for name, spec in config.items():
            try:
                server = Server([fill(a) for a in spec['command']],
                                {k: fill(v) for k, v in spec.get('env', {}).items()},
                                self.workspace, open(Path(log_dir) / f'mcp-{name}.log', 'w'))
                offered = server.request('tools/list', {})['tools']
            except (OSError, RuntimeError, ValueError) as error:
                print(f'MCP {name}: 시작 실패 ({error})')
                continue
            for tool in offered:
                if tool['name'] in spec['auto'] + spec['ask'] and tool['name'] not in self.owner:
                    self.owner[tool['name']] = (server, spec)
                    self.schemas.append({'type': 'function', 'function': {
                        'name': tool['name'], 'description': tool.get('description', ''),
                        'parameters': tool.get('inputSchema', {'type': 'object'})}})

    def needs_approval(self, name):
        if os.environ.get('AUTO_APPROVE') == '1':  # 셸 명령(RUN)과 스킬 설치는 그래도 묻는다
            return False
        return name not in self.owner[name][1]['auto']

    def images(self):
        """{경로: 수정 시각}. 도구가 만든 이미지를 찾아 화면에 보여주는 데 쓴다."""
        return {p: p.stat().st_mtime_ns for p in self.workspace.rglob('*')
                if p.suffix.lower() in IMAGE_TYPES and p.is_file()}

    def call(self, name, arguments):
        """(결과 글, [새 이미지 경로])"""
        server, spec = self.owner[name]
        for key in spec.get('confine', []):
            values = arguments.get(key) or []
            for value in values if isinstance(values, list) else [values]:
                if not (self.workspace / str(value)).resolve().is_relative_to(self.workspace):
                    return f'Error: {key} must be a relative file name inside the workspace.', []
        before = self.images()
        try:
            result = server.request('tools/call', {'name': name, 'arguments': arguments})
        except (OSError, RuntimeError, ValueError) as error:
            return f'Error: {error}', []
        texts, inline = [], []
        for part in result.get('content', []):
            if part.get('type') == 'text':
                texts.append(part['text'])
            elif part.get('type') == 'image':
                inline.append(part)
        new = sorted(p for p, stamp in self.images().items() if before.get(p) != stamp)
        if not new:
            for number, part in enumerate(inline):
                suffix = next((s for s, t in IMAGE_TYPES.items() if t == part.get('mimeType')), '.png')
                path = self.workspace / f'{name}-{time.time_ns()}-{number}{suffix}'
                path.write_bytes(base64.b64decode(part['data']))
                new.append(path)
        text = '\n'.join(texts) or '(no text output)'
        return ('Error: ' if result.get('isError') else '') + text, new
