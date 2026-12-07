# 대화 기록장 (Claude 기록 규칙)

사용자는 Claude와 나눈 질문·답변을 달력과 진행률로 보는 앱 **대화 기록장**을 쓴다.

- 앱: https://claude.ai/artifact/ENp3iziogSvn8sGTUxHwER
- artifact slug: `6c526a5c-7209-4e53-ad58-18c64636f572`
- 소스: `qa-log/index.html`

## 언제 기록하나

이 저장소에서 작업을 마쳤을 때, 또는 사용자가 "기록해줘 / 대화 기록장에 적어줘"라고 할 때,
claude-artifacts 도구(`db_query`, `db_write`)로 아래 형식에 맞춰 기록한다.
쓰기 전에 `topics` 를 읽어 맞는 주제가 있으면 그 id 를 쓰고, 없으면 새 주제를 만든다.
이미 있는 문서를 고칠 때는 읽어서 받은 version 을 `ifVersion` 으로 넘긴다.

## 데이터 형식

`topics/<id>`
```json
{"name":"주제 이름","status":"진행|보류|완료","progress":0-100,"color":0-11,
 "created":"YYYY-MM-DD","updated":"YYYY-MM-DD","goal":"목표","next":"다음 할 일"}
```

`entries/<id>` (id 예: 주제약자-MMDD, 같은 날 여러 건이면 뒤에 -2, -3. 이미 있는 id 와 겹치지 않게 먼저 확인)
```json
{"date":"YYYY-MM-DD","topic":"<topic id>","q":"사용자 질문 요약(한 문장)",
 "a":"답변 요약(1~2문장)","done":["한 일", "..."],"progress":0-100,"by":"claude",
 "link":"https://claude.ai/code/<세션 id> 또는 결과물 아티팩트 주소"}
```

- `link`: 그 기록이 나온 대화(Claude Code 세션 주소)나 결과물 주소. 앱에서 "대화 열기 / 결과물 열기" 버튼이 된다. 주제에도 대표 `link` 를 달 수 있다.

- 날짜는 한국 시간 기준.
- `by`: Claude가 대화 중 쓴 기록은 `claude`, 지난 작업에서 되살린 기록은 `restored`, 예약 작업 결과는 `auto`.
- 기록 후 해당 주제의 `progress`, `updated`, `next` 도 함께 고친다.
- 진행률은 목표 대비 Claude의 추정치이며, 사용자가 앱에서 직접 고칠 수 있다.
