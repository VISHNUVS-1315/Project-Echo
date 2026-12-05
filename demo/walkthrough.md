# Recall (Project Echo) — Repeatable Demo Walkthrough & Evaluation

## 1. Demo Dataset
The workspace starts empty by default. On **Overview**, click **Import Sample Dataset** (or `POST /demo/import`) to load the fictional sample dataset:
1. **Meeting Decision - Q1 ETL Pipeline Selection** (`Project Mercury`, `2024-02-15`, `decision`)
2. **Technical Report - Telemetry Latency & Retry Policy** (`Project Mercury`, `2024-03-01`, `update`)
3. **Project Update - Q2 Expansion & Anomaly Detection** (`Project Mercury`, `2024-03-15`, `meeting`)
4. **Postmortem - Auth Token Cache Timeout** (`Project Atlas`, `2024-01-20`, `decision`)

## 2. Core Flow Walkthrough
1. **Overview**: Verify 4 records and 2 collections (`Project Mercury`, `Project Atlas`) appear.
2. **All Documents**: Filter by `Project Mercury` or search `"latency"`. Tap any record to inspect the original source text.
3. **Ask Recall**:
   - Ask: *"Why was the streaming ETL pipeline adopted?"* → Returns grounded answer with clickable `[Meeting Decision - Q1 ETL Pipeline Selection]` source chip.
   - Follow-up: *"What happened after that?"* → Uses conversation `history` to surface Q2 expansion & anomaly detection.
   - Cross-source: *"What is the system latency?"* → Retrieves `< 5 seconds` from Technical Report.
   - Unsupported: *"What was the weather in Tokyo on March 1, 2024?"* → Reports **Insufficient Evidence** with no fabricated references.
4. **Project Memory**: Inspect the dated timeline of `decision`, `meeting`, and `update` entries.
5. **Add Knowledge & Forgotten Knowledge Discovery**:
   - Add a new note titled `"New Issue: Intermittent 401 Auth Cache Timeout"` with content `"Seeing 401 errors when Redis auth cache TTL expires before token refresh."` in `Project Atlas`.
   - Recall automatically surfaces **"Forgotten Knowledge Discovered"** pointing back to `"Postmortem - Auth Token Cache Timeout"` (`2024-01-20`).

## 3. Observed Evaluation Results
| Check | Mode Used | Expected Evidence | Actual Observation |
|---|---|---|---|
| Supported question (*ETL adoption*) | Live AI (`gemini:gemini-3.5-flash-lite`) & Search-only (`pytest`) | Performance-to-cost ratio + citation | Passed: cited `[Meeting Decision - Q1 ETL Pipeline Selection]` |
| Contextual follow-up (*What happened after that?*) | Search-only (`pytest`) | Q2 expansion / subsequent actions | Passed: `insufficient_evidence=False`, retrieved `Project Mercury` records |
| Unsupported question (*Tokyo weather*) | Search-only (`pytest`) | Insufficient evidence | Passed: `insufficient_evidence=True`, `references=[]` |
| Forgotten Knowledge Discovery | Backend (`pytest`) | Surfaces `Postmortem - Auth Token Cache Timeout` | Passed: returned matching historical record & reason |
| Manual lookup vs Recall timing | — | — | *Unmeasured in this session* |
