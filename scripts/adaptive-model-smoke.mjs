#!/usr/bin/env node

const baseUrl = (
  process.env.ADAPTIVE_MODEL_BASE_URL || 'http://localhost:8000/v1'
).replace(/\/$/, '');
const model =
  process.env.ADAPTIVE_MODEL_NAME || 'Qwen/Qwen2.5-32B-Instruct-AWQ';
const apiKey = process.env.ADAPTIVE_MODEL_API_KEY;

const prompt = `당신은 학습 코치입니다. 학생이 과거에 틀린 오답 패턴을 겨냥한 새 객관식 문제 1개를 생성하세요.

## 과목
민법

## 정답으로 삼을 개념
실종선고는 보통실종 5년, 특별실종(전쟁·선박침몰 등) 1년의 기간 경과로 청구할 수 있다.

## 학생이 실제로 골랐던 오답들 — 이 함정을 닮은 오답 보기를 만드세요
1. 보통실종 기간은 3년이다
2. 선박침몰 실종은 특별실종이 아니라 보통실종이다
3. 실종선고는 기간 경과만으로 자동 효력이 생긴다

## 출력
JSON 객체 하나만 출력하세요. 코드펜스, 마크다운, 설명문 없이 순수 JSON만 출력하세요.

{ "question": "...", "options": ["..","..","..",".."], "correctIndex": 0, "explanation": ".." }

## 규칙
1. 보기 4개. 최소 1~2개는 위 오답과 같은 오개념을 자극.
2. 실제 시험 문항을 복제하지 말 것.
3. correctIndex 는 실제 정답 보기의 0-based 위치입니다. 항상 0일 필요는 없습니다.`;

function extractJsonObject(text) {
  if (!text) return null;
  let s = String(text).trim();
  const fence = s.match(/```(?:json)?\s*([\s\S]*?)```/i);
  if (fence) s = fence[1].trim();
  if (!s.startsWith('{')) {
    const a = s.indexOf('{');
    const b = s.lastIndexOf('}');
    if (a >= 0 && b > a) s = s.slice(a, b + 1);
  }
  try {
    return JSON.parse(s);
  } catch {
    return null;
  }
}

function postJsonWithNodeHttp(urlString, body, headers) {
  return new Promise((resolve, reject) => {
    const url = new URL(urlString);
    const lib = url.protocol === 'https:' ? 'https' : 'http';

    import(lib)
      .then((httpLib) => {
        const payload = JSON.stringify(body);
        const req = httpLib.request(
          {
            method: 'POST',
            hostname: url.hostname,
            port: url.port || (url.protocol === 'https:' ? 443 : 80),
            path: `${url.pathname}${url.search}`,
            headers: {
              ...headers,
              'Content-Length': Buffer.byteLength(payload),
            },
          },
          (res) => {
            let raw = '';
            res.setEncoding('utf8');
            res.on('data', (chunk) => {
              raw += chunk;
            });
            res.on('end', () => {
              resolve({
                ok: res.statusCode >= 200 && res.statusCode < 300,
                status: res.statusCode,
                text: async () => raw,
                json: async () => JSON.parse(raw),
              });
            });
          }
        );
        req.on('error', reject);
        req.write(payload);
        req.end();
      })
      .catch(reject);
  });
}

async function postChatCompletion() {
  const url = `${baseUrl}/chat/completions`;
  const headers = {
    'Content-Type': 'application/json',
    ...(apiKey ? { Authorization: `Bearer ${apiKey}` } : {}),
  };
  const body = {
    model,
    messages: [{ role: 'user', content: prompt }],
    temperature: 0.4,
    response_format: { type: 'json_object' },
    stream: false,
  };

  if (typeof fetch === 'function') {
    return fetch(url, {
      method: 'POST',
      headers,
      body: JSON.stringify(body),
    });
  }

  return postJsonWithNodeHttp(url, body, headers);
}

async function main() {
  console.log(`[smoke] ${baseUrl}  model=${model}`);
  const t0 = Date.now();

  let res;
  try {
    res = await postChatCompletion();
  } catch (e) {
    console.error(`[smoke] FAIL connection: ${e.message}`);
    console.error('  Check server status, IP/port, firewall, and API key.');
    process.exit(1);
  }

  if (!res.ok) {
    console.error(`[smoke] FAIL HTTP ${res.status}: ${await res.text()}`);
    process.exit(1);
  }

  const data = await res.json();
  const text = data?.choices?.[0]?.message?.content ?? '';
  const ms = Date.now() - t0;
  console.log(`[smoke] response ${ms}ms\n--- raw ---\n${text}\n-----------`);

  const json = extractJsonObject(text);
  const ok =
    json &&
    typeof json.question === 'string' &&
    Array.isArray(json.options) &&
    json.options.length >= 2 &&
    Number.isInteger(json.correctIndex) &&
    json.correctIndex >= 0 &&
    json.correctIndex < json.options.length;

  if (!ok) {
    console.error(
      '[smoke] FAIL JSON contract: question/options/correctIndex invalid'
    );
    process.exit(1);
  }

  console.log(
    `[smoke] PASS options=${json.options.length}, correctIndex=${json.correctIndex}`
  );
  console.log(`  Q: ${json.question}`);
  json.options.forEach((o, i) => {
    console.log(`  ${i === json.correctIndex ? '*' : '-'} ${o}`);
  });
}

main();

