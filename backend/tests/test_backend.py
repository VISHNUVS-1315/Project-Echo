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
    assert demo.json()["imported"] == 4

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


def test_async_upload_dedup_citations_and_gemini_multimodal(client, monkeypatch):
    tc, _ = client

    # 1. Structured citation with Page marker and filename
    pdf_bytes = _make_minimal_pdf("Latency target is under 4 seconds for Project Echo.")
    up1 = tc.post(
        "/upload/",
        data={"title": "Echo Latency PDF", "project": "Echo"},
        files={"file": ("latency_spec.pdf", pdf_bytes, "application/pdf")},
    )
    assert up1.status_code == 201
    r1 = up1.json()
    assert r1["status"] == "ready"
    assert r1["filename"] == "latency_spec.pdf"

    ans = tc.post(
        "/questions/",
        json={"question": "What is the latency target for Project Echo?"},
    ).json()
    assert ans["references"][0]["filename"] == "latency_spec.pdf"
    assert ans["references"][0]["location"] == "Page 1"

    # 2. Unchanged file reuses extraction without re-running parser/AI
    up2 = tc.post(
        "/upload/",
        data={"title": "Echo Latency PDF Copy", "project": "Echo"},
        files={"file": ("latency_copy.pdf", pdf_bytes, "application/pdf")},
    )
    assert up2.status_code == 201
    assert up2.json()["metadata"].get("reused_extraction") is True

    # 3. Background async_process=true returns 202 and completes to ready
    import time
    up_async = tc.post(
        "/upload/",
        data={"title": "Async Spec", "async_process": "true"},
        files={"file": ("async_notes.txt", b"Async background extraction verified.", "text/plain")},
    )
    assert up_async.status_code == 202
    rec_id = up_async.json()["id"]
    assert up_async.json()["status"] == "processing"

    final_status = "processing"
    for _ in range(20):
        polled = tc.get(f"/records/{rec_id}").json()
        final_status = polled["status"]
        if final_status in ("ready", "failed"):
            break
        time.sleep(0.05)
    assert final_status == "ready"

    # 4. Mocked Gemini multimodal image understanding
    import io
    from PIL import Image
    import file_ingestion

    img_buf = io.BytesIO()
    Image.new("RGB", (40, 40), color=(255, 255, 255)).save(img_buf, format="PNG")
    monkeypatch.setenv("GEMINI_API_KEY", "test-key")
    monkeypatch.setenv("AI_PROVIDER", "auto")
    monkeypatch.setattr(
        file_ingestion,
        "extract_multimodal_with_gemini",
        lambda raw, mime, prompt: ("Architecture diagram shows FastAPI -> SQLite.", "gemini_multimodal:gemini-3.5-flash-lite"),
    )
    img_resp = tc.post(
        "/upload/",
        data={"title": "Architecture Diagram"},
        files={"file": ("diagram.png", img_buf.getvalue(), "image/png")},
    )
    assert img_resp.status_code == 201
    assert img_resp.json()["source_type"] == "image"
    assert "FastAPI -> SQLite" in img_resp.json()["content"]
