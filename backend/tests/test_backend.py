"""Comprehensive tests for Recall (Project Echo) FastAPI backend."""

import os
import sys
from pathlib import Path

import pytest
from fastapi.testclient import TestClient

BACKEND_DIR = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(BACKEND_DIR))


def _make_minimal_pdf(text: str) -> bytes:
    """Create a minimal valid text-based PDF in memory without external dependencies."""
    escaped = text.replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")
    stream = f"BT /F1 12 Tf 72 720 Td ({escaped}) Tj ET".encode("latin-1", errors="replace")
    objects = [
        b"1 0 obj << /Type /Catalog /Pages 2 0 R >> endobj\n",
        b"2 0 obj << /Type /Pages /Kids [3 0 R] /Count 1 >> endobj\n",
        b"3 0 obj << /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >> endobj\n",
        f"4 0 obj << /Length {len(stream)} >> stream\n".encode() + stream + b"\nendstream endobj\n",
        b"5 0 obj << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> endobj\n",
    ]
    header = b"%PDF-1.4\n"
    offsets = []
    body = bytearray(header)
    for obj in objects:
        offsets.append(len(body))
        body.extend(obj)
    xref_pos = len(body)
    body.extend(f"xref\n0 {len(objects) + 1}\n0000000000 65535 f \n".encode())
    for off in offsets:
        body.extend(f"{off:010d} 00000 n \n".encode())
    body.extend(
        f"trailer << /Size {len(objects) + 1} /Root 1 0 R >>\nstartxref\n{xref_pos}\n%%EOF\n".encode()
    )
    return bytes(body)


@pytest.fixture()
def client(tmp_path, monkeypatch):
    """Provide a TestClient backed by an isolated temporary SQLite database."""
    db_file = tmp_path / "test_echo.db"
    upload_dir = tmp_path / "uploads"
    monkeypatch.setenv("ECHO_DB_PATH", str(db_file))
    monkeypatch.setenv("ECHO_UPLOAD_DIR", str(upload_dir))
    monkeypatch.setenv("AI_PROVIDER", "none")

    import importlib
    import app as backend_app

    importlib.reload(backend_app)
    backend_app.init_db()
    return TestClient(backend_app.app), backend_app


def test_health_and_empty_state(client):
    tc, _ = client
    resp = tc.get("/health")
    assert resp.status_code == 200
    data = resp.json()
    assert data["status"] == "healthy"
    assert data["records_count"] == 0
    assert data["ai_configured"] is False

    assert tc.get("/records/").json() == []
    assert tc.get("/timeline/").json() == []
    assert tc.get("/projects/").json() == []


def test_record_crud_filtering_and_persistence(client, tmp_path, monkeypatch):
    tc, backend_app = client

    r1 = tc.post(
        "/records/",
        json={
            "title": "Decision: Use Streaming ETL",
            "content": "We adopted streaming ETL for 5-second latency on sensor data.",
            "source_type": "note",
            "project": "Project Mercury",
            "date_recorded": "2024-02-15",
            "entry_type": "decision",
        },
    )
    assert r1.status_code == 201
    rec1 = r1.json()
    assert rec1["project"] == "Project Mercury"

    # Original record retrieval
    fetched = tc.get(f"/records/{rec1['id']}")
    assert fetched.status_code == 200
    assert fetched.json()["content"] == rec1["content"]

    # Project filtering
    tc.post(
        "/records/",
        json={
            "title": "Atlas Auth Note",
            "content": "Redis token cache TTL increased by 5 minutes.",
            "source_type": "note",
            "project": "Project Atlas",
            "date_recorded": "2024-01-20",
        },
    )
    mercury = tc.get("/records/", params={"project": "Project Mercury"}).json()
    assert len(mercury) == 1
    assert mercury[0]["title"] == "Decision: Use Streaming ETL"

    # Search filtering
    searched = tc.get("/records/", params={"q": "Redis"}).json()
    assert len(searched) == 1
    assert searched[0]["project"] == "Project Atlas"

    # Timeline consistency
    tl = tc.get("/timeline/", params={"project": "Project Mercury"}).json()
    assert len(tl) == 1
    assert tl[0]["type"] == "decision"
    assert tl[0]["project"] == "Project Mercury"

    # Persistence across DB re-init
    backend_app.init_db()
    assert len(tc.get("/records/").json()) == 2


def test_txt_and_pdf_upload_and_error_handling(client):
    tc, _ = client

    # Valid UTF-8 TXT upload
    txt_resp = tc.post(
        "/upload/",
        data={"title": "UTF-8 Architecture Notes", "project": "Project Mercury"},
        files={"file": ("notes.txt", "Latency target is < 5s — verified!".encode("utf-8"), "text/plain")},
    )
    assert txt_resp.status_code == 201
    assert txt_resp.json()["source_type"] == "txt"
    assert "verified!" in txt_resp.json()["content"]

    # Valid text-based PDF upload
    pdf_bytes = _make_minimal_pdf("Q2 goal expands coverage to 50 sensor nodes.")
    pdf_resp = tc.post(
        "/upload/",
        data={"title": "Q2 Roadmap PDF", "project": "Project Mercury"},
        files={"file": ("roadmap.pdf", pdf_bytes, "application/pdf")},
    )
    assert pdf_resp.status_code == 201
    assert pdf_resp.json()["source_type"] == "pdf"
    assert "50 sensor nodes" in pdf_resp.json()["content"]

    # Empty upload rejected
    empty_resp = tc.post(
        "/upload/",
        data={"title": "Empty"},
        files={"file": ("empty.txt", b"   ", "text/plain")},
    )
    assert empty_resp.status_code == 400

    # Malformed PDF rejected
    bad_pdf = tc.post(
        "/upload/",
        data={"title": "Bad PDF"},
        files={"file": ("bad.pdf", b"not-a-pdf", "application/pdf")},
    )
    assert bad_pdf.status_code == 400

    # Unsupported extension rejected
    bad_ext = tc.post(
        "/upload/",
        data={"title": "Exe"},
        files={"file": ("bad.exe", b"mz", "application/octet-stream")},
    )
    assert bad_ext.status_code == 400


def test_qa_cross_source_followup_unsupported_and_forgotten_knowledge(client):
    tc, _ = client
    demo = tc.post("/demo/import")
    assert demo.status_code == 200
    assert demo.json()["imported"] == 12

    # Supported question
    q1 = tc.post(
        "/questions/",
        json={"question": "Why was the streaming ETL pipeline adopted?", "project": "Project Mercury"},
    ).json()
    assert q1["search_only"] is True
    assert q1["insufficient_evidence"] is False
    assert len(q1["references"]) >= 1

    # Contextual follow-up
    q2 = tc.post(
        "/questions/",
        json={
            "question": "What happened after that?",
            "project": "Project Mercury",
            "history": [
                {"role": "user", "content": "Why was the streaming ETL pipeline adopted?"},
                {"role": "assistant", "content": q1["answer"]},
            ],
        },
    ).json()
    assert q2["insufficient_evidence"] is False
    assert len(q2["references"]) >= 1

    # Unsupported question
    q3 = tc.post(
        "/questions/",
        json={"question": "What was the weather in Tokyo on March 1, 2024?"},
    ).json()
    assert q3["insufficient_evidence"] is True
    assert q3["references"] == []

    # Forgotten Knowledge Discovery when adding a related issue
    fk_resp = tc.post(
        "/records/",
        json={
            "title": "New Issue: Intermittent 401 Auth Cache Timeout",
            "content": "Seeing 401 errors when Redis auth cache TTL expires before token refresh.",
            "source_type": "note",
            "project": "Project Atlas",
        },
    )
    assert fk_resp.status_code == 201
    fk_list = fk_resp.json()["forgotten_knowledge"]
    assert len(fk_list) >= 1
    assert "Auth Token Cache Timeout" in fk_list[0]["title"]


def test_question_source_type_scope_and_validation(client):
    tc, _ = client
    for source_type in ("pdf", "txt", "note"):
        tc.post("/records/", json={
            "title": f"Battery decision {source_type}",
            "content": "Lithium batteries were selected to reduce vehicle weight.",
            "source_type": source_type,
            "project": "Vehicle",
        })
    for source_type in ("pdf", "txt", "note"):
        response = tc.post("/questions/", json={
            "question": "Why were lithium batteries selected?",
            "project": "Vehicle",
            "source_type": source_type,
        })
        assert response.status_code == 200
        answer = response.json()
        assert answer["references"]
        assert {r["source_type"] for r in answer["references"]} == {source_type}
    unfiltered = tc.post("/questions/", json={
        "question": "Why were lithium batteries selected?",
    }).json()
    assert {r["source_type"] for r in unfiltered["references"]} == {"pdf", "txt", "note"}
    assert tc.post("/questions/", json={
        "question": "Battery decision", "source_type": "exe",
    }).status_code == 422
    missing = tc.post("/questions/", json={
        "question": "Battery decision", "project": "Other", "source_type": "pdf",
    }).json()
    assert missing["insufficient_evidence"] is True
    assert missing["references"] == []


def test_project_detail_report_and_owner_evidence(client):
    tc, _ = client
    tc.post('/records/', json={'title':'Frame review','content':'Weight issue is pending. Owner: Vishnu. Vishnu will update CAD by Friday.','source_type':'note','project':'Forge'})
    tc.post('/records/', json={'title':'Private other project','content':'Unrelated information','source_type':'note','project':'Other'})
    result = tc.post('/questions/', json={'question':'Give full details and summarize','project':'Forge'}).json()
    assert result['search_only'] is True
    assert result['coverage']['records_in_scope'] == 1
    assert result['coverage']['records_reviewed'] == 1
    assert 'Owner: Vishnu' in result['answer']
    assert 'Recorded problems' in result['answer']
    assert len(result['references']) == 1
    assert result['references'][0]['project'] == 'Forge'


def test_generated_detail_answer_keeps_coverage(client, monkeypatch):
    tc, backend = client
    tc.post('/records/', json={'title':'Frame','content':'Steel tubing selected.','source_type':'note','project':'Forge'})
    async def generate(question, passages, **kwargs):
        assert kwargs['coverage']['records_reviewed'] == 1
        return 'Summary: steel tubing selected. [Frame]', 'adaption_labs:test-model'
    monkeypatch.setattr(backend, 'generate_grounded_answer', generate)
    result = tc.post('/questions/', json={'question':'Summarize','project':'Forge'}).json()
    assert result['search_only'] is False
    assert result['provider'] == 'adaption_labs:test-model'
    assert 'Coverage: reviewed 1 of 1' in result['answer']


def test_missing_api_key_reports_safe_diagnostic(client, monkeypatch):
    tc, _ = client
    monkeypatch.setenv("AI_PROVIDER", "adaption_labs")
    monkeypatch.delenv("ADAPTION_API_KEY", raising=False)
    tc.post("/records/", json={"title": "Spec", "content": "Aluminum frame chosen.", "source_type": "note", "project": "Nova"})
    health = tc.get("/health").json()
    assert health["ai_configured"] is False
    assert str(health["ai_diagnostic"]).startswith("missing_credentials")
    res = tc.post("/questions/", json={"question": "What frame was chosen?", "project": "Nova"}).json()
    assert res["search_only"] is True
    assert str(res["diagnostic"]).startswith("missing_credentials")


def test_provider_failure_diagnostics_without_secret_leak(client, monkeypatch):
    import httpx
    import ai_provider

    tc, _ = client
    tc.post("/records/", json={"title": "Spec", "content": "Aluminum frame chosen.", "source_type": "note", "project": "Nova"})
    monkeypatch.setenv("AI_PROVIDER", "adaption_labs")
    monkeypatch.setenv("ADAPTION_API_KEY", "pt_live_super_secret_should_never_leak")

    class FakeResp:
        def __init__(self, status_code, text="err"):
            self.status_code = status_code
            self.text = text

        def raise_for_status(self):
            req = httpx.Request("POST", "https://api.prod.adaptionlabs.ai/api/v1/responses")
            raise httpx.HTTPStatusError(f"HTTP {self.status_code}", request=req, response=httpx.Response(self.status_code, request=req, text=self.text))

    for status_code, expected_diag in [(401, "authentication_failed"), (429, "rate_limited"), (404, "model_unavailable")]:
        class FakeClient:
            def __init__(self, *a, **kw): pass
            async def __aenter__(self): return self
            async def __aexit__(self, *a): return False
            async def post(self, *a, **kw): return FakeResp(status_code)

        monkeypatch.setattr(ai_provider.httpx, "AsyncClient", FakeClient)
        res = tc.post("/questions/", json={"question": "What frame was chosen?", "project": "Nova", "ai_provider": "adaption_labs"}).json()
        assert res["search_only"] is True
        assert expected_diag in str(res["diagnostic"])
        assert "pt_live_super_secret_should_never_leak" not in res["answer"]

    class TimeoutClient:
        def __init__(self, *a, **kw): pass
        async def __aenter__(self): return self
        async def __aexit__(self, *a): return False
        async def post(self, *a, **kw): raise httpx.ReadTimeout("timed out")

    monkeypatch.setattr(ai_provider.httpx, "AsyncClient", TimeoutClient)
    res = tc.post("/questions/", json={"question": "What frame was chosen?", "project": "Nova", "ai_provider": "adaption_labs"}).json()
    assert res["search_only"] is True
    assert "timeout" in str(res["diagnostic"])


def test_long_document_late_page_and_record_ids_isolation(client):
    tc, _ = client
    pages = "\n".join(f"[Page {i}]\n" + (f"Routine status check on module {i}. " * 4) for i in range(1, 20))
    long_doc = pages + "\n[Page 20]\nFinal sign-off pending: Brake caliper bracket requires thermal shield update."
    r1 = tc.post("/records/", json={"title": "Long Spec", "content": long_doc, "source_type": "pdf", "project": "Atlas"}).json()
    r2 = tc.post("/records/", json={"title": "Other Doc", "content": "Unrelated thermal shield note in other doc.", "source_type": "note", "project": "Atlas"}).json()

    res = tc.post("/questions/", json={
        "question": "What is pending for the brake caliper bracket?",
        "project": "Atlas",
        "record_ids": [r1["id"]],
    }).json()
    assert [ref["record_id"] for ref in res["references"]] == [r1["id"]]
    assert "Page 20" in (res["references"][0]["location"] or "")
    assert "Brake caliper bracket" in res["answer"]
    assert "Owner not assigned in the available records." in res["answer"]
    assert r2["id"] not in {ref["record_id"] for ref in res["references"]}


def test_conflicting_updates_and_followups(client):
    tc, _ = client
    tc.post("/records/", json={
        "title": "March Architecture Note",
        "content": "Decision: Use PostgreSQL for telemetry storage.",
        "source_type": "note",
        "project": "Echo",
        "date_recorded": "2026-03-01",
    })
    tc.post("/records/", json={
        "title": "April Architecture Update",
        "content": "Decision: Switch telemetry storage from PostgreSQL to ClickHouse due to query latency.",
        "source_type": "note",
        "project": "Echo",
        "date_recorded": "2026-04-10",
    })
    first = tc.post("/questions/", json={"question": "Summarize telemetry storage decisions", "project": "Echo"}).json()
    assert len(first["references"]) == 2
    followup = tc.post("/questions/", json={
        "question": "Why?",
        "project": "Echo",
        "history": [
            {"role": "user", "content": "Summarize telemetry storage decisions"},
            {"role": "assistant", "content": first["answer"]},
        ],
    }).json()
    assert followup["insufficient_evidence"] is False
    assert "ClickHouse" in followup["answer"] or "PostgreSQL" in followup["answer"]


def test_starter_questions_and_all_projects_summary_find_evidence(client):
    tc, _ = client
    tc.post("/demo/import")

    for question in (
        "Why did we choose this design?",
        "What problems did we record last time?",
        "What changed after the review?",
        "Summarize",
        "Give a summary of everything",
    ):
        res = tc.post("/questions/", json={"question": question}).json()
        assert res["insufficient_evidence"] is False, f"Expected evidence for: {question}"
        assert res["references"], f"Expected references for: {question}"
