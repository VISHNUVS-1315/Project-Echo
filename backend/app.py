"""Recall (Project Echo) Backend - AI Organizational Memory API."""

import asyncio
import io
import json
import os
import sqlite3
import uuid
from datetime import datetime, timezone
from pathlib import Path
from typing import Any, Dict, List, Optional

from dotenv import load_dotenv
from fastapi import FastAPI, File, Form, HTTPException, UploadFile
from fastapi.middleware.cors import CORSMiddleware
from starlette.concurrency import run_in_threadpool
from file_ingestion import GROUPS, MAX_BYTES, ExtractionError, ExtractionUnavailable, extract_file, format_availability
from pydantic import BaseModel, Field
from pypdf import PdfReader

from ai_provider import generate_grounded_answer, get_ai_status
from answer_context import prepare_evidence, extractive_report
from retrieval import find_forgotten_knowledge, normalize_text, retrieve_passages

BASE_DIR = Path(__file__).parent
load_dotenv(BASE_DIR / ".env")

_db_env = os.getenv("ECHO_DB_PATH", "database/echo.db")
DB_PATH = Path(_db_env) if Path(_db_env).is_absolute() else BASE_DIR / _db_env

_upload_env = os.getenv("ECHO_UPLOAD_DIR", "uploads")
UPLOAD_DIR = Path(_upload_env) if Path(_upload_env).is_absolute() else BASE_DIR / _upload_env

MAX_UPLOAD_BYTES = MAX_BYTES
EXTRACTION_LOCK = asyncio.Semaphore(1)


def get_connection() -> sqlite3.Connection:
    """Open a SQLite connection with row factory and foreign keys enabled."""
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(DB_PATH), timeout=15.0)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON")
    return conn


def init_db() -> None:
    """Initialize SQLite database tables and indexes."""
    with get_connection() as conn:
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS records (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                content TEXT NOT NULL,
                source_type TEXT NOT NULL,
                source_path TEXT,
                project TEXT,
                date_added TEXT NOT NULL,
                date_recorded TEXT,
                metadata TEXT
            )
            """
        )
        conn.execute(
            """
            CREATE TABLE IF NOT EXISTS timeline (
                id TEXT PRIMARY KEY,
                record_id TEXT NOT NULL,
                title TEXT NOT NULL,
                date TEXT NOT NULL,
                type TEXT NOT NULL,
                content TEXT,
                project TEXT,
                FOREIGN KEY (record_id) REFERENCES records(id) ON DELETE CASCADE
            )
            """
        )
        # Migrate older DBs that lacked timeline.project
        cols = {row["name"] for row in conn.execute("PRAGMA table_info(timeline)").fetchall()}
        if "project" not in cols:
            conn.execute("ALTER TABLE timeline ADD COLUMN project TEXT")

        conn.execute("CREATE INDEX IF NOT EXISTS idx_records_project ON records(project)")
        conn.execute("CREATE INDEX IF NOT EXISTS idx_records_date ON records(date_added)")
        conn.execute("CREATE INDEX IF NOT EXISTS idx_timeline_record ON timeline(record_id)")
        conn.commit()


init_db()


# --- Pydantic Models ---


class RecordCreate(BaseModel):
    title: str
    content: str
    source_type: str = "note"
    source_path: Optional[str] = None
    project: Optional[str] = None
    date_recorded: Optional[str] = None
    entry_type: Optional[str] = "update"
    metadata: Optional[Dict[str, Any]] = Field(default_factory=dict)


class ForgottenKnowledgeSuggestion(BaseModel):
    record_id: str
    title: str
    project: Optional[str] = None
    date_recorded: Optional[str] = None
    source_type: str
    snippet: str
    relevance_reason: str


class Record(BaseModel):
    id: str
    title: str
    content: str
    source_type: str
    source_path: Optional[str] = None
    project: Optional[str] = None
    date_added: str
    date_recorded: Optional[str] = None
    metadata: Dict[str, Any] = Field(default_factory=dict)
    forgotten_knowledge: List[ForgottenKnowledgeSuggestion] = Field(default_factory=list)


class TimelineEntry(BaseModel):
    id: str = ""
    record_id: str = ""
    title: str
    date: str
    type: str = "update"
    content: Optional[str] = None
    project: Optional[str] = None


class ChatMessage(BaseModel):
    role: str
    content: str


class QuestionRequest(BaseModel):
    question: str
    project: Optional[str] = None
    history: List[ChatMessage] = Field(default_factory=list)
    ai_provider: Optional[str] = None
    source_type: Optional[str] = Field(default=None, pattern=r"^(note|txt|pdf|document|spreadsheet|presentation|image|audio|video)$")
    record_ids: Optional[List[str]] = None


class AnswerResponse(BaseModel):
    answer: str
    references: List[Dict[str, Any]]
    search_only: bool = False
    insufficient_evidence: bool = False
    provider: str = "search_only"
    diagnostic: Optional[str] = None
    coverage: Dict[str, Any] = Field(default_factory=dict)


class ProjectSummary(BaseModel):
    name: str
    record_count: int


# --- FastAPI App ---

cors_raw = os.getenv("CORS_ORIGINS", "*").strip()
cors_origins = ["*"] if cors_raw == "*" else [o.strip() for o in cors_raw.split(",") if o.strip()]

app = FastAPI(title="Recall - Project Echo Backend", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=cors_origins,
    allow_credentials=cors_origins != ["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)


def _utc_now_str() -> str:
    return datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M:%S")


def _row_to_record(row: sqlite3.Row, forgotten: Optional[List[Dict[str, Any]]] = None) -> Record:
    meta = {}
    if row["metadata"]:
        try:
            meta = json.loads(row["metadata"])
        except json.JSONDecodeError:
            meta = {}
    return Record(
        id=row["id"],
        title=row["title"],
        content=row["content"],
        source_type=row["source_type"],
        source_path=row["source_path"],
        project=row["project"],
        date_added=row["date_added"],
        date_recorded=row["date_recorded"],
        metadata=meta,
        forgotten_knowledge=[ForgottenKnowledgeSuggestion(**s) for s in (forgotten or [])],
    )


def _extract_pdf_text(raw_bytes: bytes) -> str:
    """Extract UTF-8 text from a text-based PDF."""
    try:
        reader = PdfReader(io.BytesIO(raw_bytes))
    except Exception as exc:
        raise HTTPException(status_code=400, detail=f"Malformed PDF file: {exc}") from exc

    pages_text: List[str] = []
    for page in reader.pages:
        txt = page.extract_text() or ""
        if txt.strip():
            pages_text.append(txt.strip())

    combined = "\n\n".join(pages_text).strip()
    if not combined:
        raise HTTPException(
            status_code=400,
            detail="PDF contains no extractable text (scanned/image-only PDFs are not supported).",
        )
    return combined


def _extract_txt_text(raw_bytes: bytes) -> str:
    """Decode UTF-8 (or fallback replacement) text from a TXT upload."""
    try:
        text = raw_bytes.decode("utf-8")
    except UnicodeDecodeError:
        text = raw_bytes.decode("utf-8", errors="replace")
    if not text.strip():
        raise HTTPException(status_code=400, detail="Uploaded text document is empty.")
    return text.strip()


def _create_record_atomic(
    title: str,
    content: str,
    source_type: str,
    source_path: Optional[str],
    project: Optional[str],
    date_recorded: Optional[str],
    entry_type: str = "update",
    metadata: Optional[Dict[str, Any]] = None,
    record_id: Optional[str] = None,
) -> Record:
    clean_title = title.strip()
    clean_content = content.strip()
    if not clean_title:
        raise HTTPException(status_code=400, detail="Title cannot be empty.")
    if not clean_content:
        raise HTTPException(status_code=400, detail="Content cannot be empty.")

    rec_id = record_id or str(uuid.uuid4())
    date_added = _utc_now_str()
    clean_project = project.strip() if project and project.strip() else None
    clean_date_rec = date_recorded.strip() if date_recorded and date_recorded.strip() else date_added[:10]
    timeline_type = entry_type if entry_type in ("decision", "meeting", "update") else "update"

    meta = dict(metadata or {})
    meta.update({"source_type": source_type, "project": clean_project})
    if source_path:
        meta["source_path"] = source_path

    with get_connection() as conn:
        existing_rows = [
            dict(r)
            for r in conn.execute(
                "SELECT id, title, content, source_type, source_path, project, date_added, date_recorded FROM records"
            ).fetchall()
        ]
        forgotten = find_forgotten_knowledge(clean_title, clean_content, existing_rows, exclude_id=rec_id)

        conn.execute(
            """
            INSERT INTO records (id, title, content, source_type, source_path, project, date_added, date_recorded, metadata)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
            (
                rec_id,
                clean_title,
                clean_content,
                source_type,
                source_path,
                clean_project,
                date_added,
                clean_date_rec,
                json.dumps(meta),
            ),
        )
        conn.execute(
            """
            INSERT INTO timeline (id, record_id, title, date, type, content, project)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            (
                str(uuid.uuid4()),
                rec_id,
                clean_title,
                clean_date_rec,
                timeline_type,
                clean_content[:240],
                clean_project,
            ),
        )
        conn.commit()
        row = conn.execute("SELECT * FROM records WHERE id = ?", (rec_id,)).fetchone()

    return _row_to_record(row, forgotten=forgotten)


# --- API Routes ---


@app.get("/")
async def root():
    return {"message": "Recall (Project Echo) Backend is running"}


@app.get("/health")
async def health():
    ai = get_ai_status()
    with get_connection() as conn:
        count = conn.execute("SELECT COUNT(*) AS cnt FROM records").fetchone()["cnt"]
    return {
        "status": "healthy",
        "ai_configured": ai["configured"],
        "ai_provider": ai["provider"],
        "ai_model": ai["model"],
        "available_providers": ai.get("available_providers", []),
        "ai_diagnostic": ai.get("diagnostic"),
        "records_count": count,
    }


@app.get("/projects/", response_model=List[ProjectSummary])
async def list_projects():
    with get_connection() as conn:
        rows = conn.execute(
            """
            SELECT COALESCE(NULLIF(TRIM(project), ''), 'Uncategorized') AS name,
                   COUNT(*) AS record_count
            FROM records
            GROUP BY name
            ORDER BY record_count DESC, name ASC
            """
        ).fetchall()
    return [ProjectSummary(name=r["name"], record_count=r["record_count"]) for r in rows]


@app.post("/records/", response_model=Record, status_code=201)
async def create_record(record: RecordCreate):
    """Create a new knowledge record and its dated memory entry atomically."""
    return _create_record_atomic(
        title=record.title,
        content=record.content,
        source_type=record.source_type or "note",
        source_path=record.source_path,
        project=record.project,
        date_recorded=record.date_recorded,
        entry_type=record.entry_type or "update",
        metadata=record.metadata,
    )


@app.get("/records/", response_model=List[Record])
async def list_records(
    project: Optional[str] = None,
    q: Optional[str] = None,
    source_type: Optional[str] = None,
):
    """List knowledge records with optional project, source_type, and search filtering."""
    query = "SELECT * FROM records WHERE 1=1"
    params: List[Any] = []

    if project and project.strip() and project.strip().lower() != "all projects":
        if project.strip().lower() == "uncategorized":
            query += " AND (project IS NULL OR TRIM(project) = '')"
        else:
            query += " AND project = ?"
            params.append(project.strip())

    if source_type and source_type.strip():
        query += " AND LOWER(source_type) = ?"
        params.append(source_type.strip().lower())

    query += " ORDER BY date_added DESC"

    with get_connection() as conn:
        rows = conn.execute(query, tuple(params)).fetchall()

    records = [_row_to_record(r) for r in rows]
    if q and q.strip():
        needle = normalize_text(q)
        records = [
            r
            for r in records
            if needle in normalize_text(r.title)
            or needle in normalize_text(r.content)
            or needle in normalize_text(r.project or "")
        ]
    return records


@app.get("/records/{record_id}", response_model=Record)
async def get_record(record_id: str):
    """Retrieve an original record by ID for citation viewing."""
    with get_connection() as conn:
        row = conn.execute("SELECT * FROM records WHERE id = ?", (record_id,)).fetchone()
    if not row:
        raise HTTPException(status_code=404, detail="Record not found")
    return _row_to_record(row)


@app.delete("/records/{record_id}")
async def delete_record(record_id: str):
    """Delete a record and its linked timeline entries."""
    with get_connection() as conn:
        row = conn.execute("SELECT id, source_path FROM records WHERE id = ?", (record_id,)).fetchone()
        if not row:
            raise HTTPException(status_code=404, detail="Record not found")
        conn.execute("DELETE FROM timeline WHERE record_id = ?", (record_id,))
        conn.execute("DELETE FROM records WHERE id = ?", (record_id,))
        conn.commit()
    if row["source_path"]:
        uploaded = Path(row["source_path"])
        # Only remove managed upload files, never a user-supplied source path.
        if uploaded.parent.resolve() == UPLOAD_DIR.resolve() and uploaded.name.startswith(record_id + "."):
            uploaded.unlink(missing_ok=True)
    return {"deleted": True, "id": record_id}


@app.post("/upload/", response_model=Record, status_code=201)
async def upload_file(
    title: str = Form(...),
    project: Optional[str] = Form(None),
    date_recorded: Optional[str] = Form(None),
    entry_type: Optional[str] = Form("update"),
    file: UploadFile = File(...),
):
    """Extract readable content before adding it to organizational memory."""
    if not title.strip():
        raise HTTPException(status_code=400, detail="Title cannot be empty.")
    filename = file.filename or "upload.txt"
    try:
        chunks = bytearray()
        while chunk := await file.read(1024 * 1024):
            chunks.extend(chunk)
            if len(chunks) > MAX_UPLOAD_BYTES:
                raise HTTPException(status_code=413, detail="File exceeds the 50 MB upload limit.")
        raw_bytes = bytes(chunks)
        async with EXTRACTION_LOCK:
            extracted, source_type, extraction_meta = await run_in_threadpool(extract_file, raw_bytes, filename)
    except ExtractionUnavailable as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    except ExtractionError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    finally:
        await file.close()
    rec_id = str(uuid.uuid4())
    UPLOAD_DIR.mkdir(parents=True, exist_ok=True)
    stored_path = UPLOAD_DIR / f"{rec_id}{Path(filename).suffix.lower()}"
    stored_path.write_bytes(raw_bytes)
    try:
        return _create_record_atomic(
            title=title, content=extracted, source_type=source_type,
            source_path=str(stored_path), project=project, date_recorded=date_recorded,
            entry_type=entry_type or "update",
            metadata={"original_filename": filename, "size_bytes": len(raw_bytes), **extraction_meta},
            record_id=rec_id,
        )
    except Exception:
        stored_path.unlink(missing_ok=True)
        raise


@app.get("/file-formats/")
async def file_formats():
    return {"groups": GROUPS, "available_extensions": format_availability(), "max_upload_bytes": MAX_UPLOAD_BYTES,
            "max_media_seconds": 600, "max_pdf_pages": 50}



@app.post("/questions/", response_model=AnswerResponse)
async def ask_question(question_req: QuestionRequest):
    """Retrieve relevant passages across records and answer with source citations."""
    clean_q = question_req.question.strip()
    if not clean_q:
        raise HTTPException(status_code=400, detail="Question cannot be empty.")

    with get_connection() as conn:
        if question_req.project and question_req.project.strip() and question_req.project.strip().lower() != "all projects":
            rows = conn.execute(
                "SELECT * FROM records WHERE project = ?",
                (question_req.project.strip(),),
            ).fetchall()
        else:
            rows = conn.execute("SELECT * FROM records").fetchall()

    records = []
    for r in rows:
        d = dict(r)
        if isinstance(d.get("metadata"), str):
            try:
                d["metadata"] = json.loads(d["metadata"])
            except Exception:
                d["metadata"] = {}
        records.append(d)
    if question_req.source_type:
        records = [r for r in records if r["source_type"].lower() == question_req.source_type]
    scoped_to_records = False
    if question_req.record_ids:
        allowed_ids = {rid.strip() for rid in question_req.record_ids if rid and rid.strip()}
        if allowed_ids:
            scoped_to_records = True
            records = [r for r in records if r["id"] in allowed_ids]
    history_dicts = [{"role": m.role, "content": m.content} for m in question_req.history]
    passages, coverage = prepare_evidence(
        clean_q,
        records,
        history_dicts,
        question_req.project,
        scoped_to_records=scoped_to_records,
    )

    if not passages:
        ai = get_ai_status()
        return AnswerResponse(
            answer=(
                "I couldn't find sufficient evidence in the stored organizational records "
                "to answer this question. Try adding relevant records or selecting 'All Projects'."
            ),
            references=[],
            search_only=not ai["configured"],
            insufficient_evidence=True,
            provider=ai["provider"] if ai["configured"] else "search_only",
        )

    seen_ref_ids = set()
    references = []
    for p in passages:
        if p["record_id"] in seen_ref_ids:
            continue
        seen_ref_ids.add(p["record_id"])
        references.append(
            {
                "record_id": p["record_id"],
                "title": p["title"],
                "filename": p.get("filename"),
                "location": p.get("location"),
                "source_type": p["source_type"],
                "source_path": p["source_path"],
                "project": p["project"],
                "date_recorded": p["date_recorded"],
                "snippet": p["snippet"],
                "score": p["score"],
            }
        )

    generated = await generate_grounded_answer(
        clean_q,
        passages,
        history=history_dicts,
        requested_provider=question_req.ai_provider,
        coverage=coverage,
    )
    if len(generated) == 3:
        ai_answer, provider_used, diagnostic = generated
    else:
        ai_answer, provider_used = generated
        diagnostic = None
    if ai_answer is not None:
        lowered = ai_answer.lower()
        insufficient = any(
            phrase in lowered
            for phrase in (
                "insufficient evidence",
                "do not contain enough",
                "not mentioned in the",
                "cannot be answered from the",
            )
        )
        return AnswerResponse(
            answer=ai_answer + "\n\nCoverage: reviewed " + str(coverage["records_reviewed"]) +
                   " of " + str(coverage["records_in_scope"]) + " records in scope." +
                   (" Context limit reached; open sources for remaining details." if coverage["partial"] else ""),
            coverage=coverage,
            references=references,
            search_only=False,
            insufficient_evidence=insufficient,
            provider=provider_used,
            diagnostic=None,
        )

    fallback_answer = extractive_report(passages, coverage)
    return AnswerResponse(
        answer=fallback_answer,
        coverage=coverage,
        references=references,
        search_only=True,
        insufficient_evidence=False,
        provider="search_only",
        diagnostic=diagnostic,
    )


@app.post("/timeline/", response_model=TimelineEntry, status_code=201)
async def add_timeline_entry(entry: TimelineEntry):
    """Add a dated timeline entry (decision, meeting, update)."""
    if not entry.title.strip():
        raise HTTPException(status_code=400, detail="Timeline title cannot be empty.")

    entry_id = entry.id.strip() or str(uuid.uuid4())
    date_val = entry.date.strip() or _utc_now_str()[:10]
    type_val = entry.type if entry.type in ("decision", "meeting", "update") else "update"

    with get_connection() as conn:
        rec_id = entry.record_id.strip()
        if not rec_id:
            # Create a backing note record atomically so foreign key & citation viewing always work
            rec_id = str(uuid.uuid4())
            conn.execute(
                """
                INSERT INTO records (id, title, content, source_type, source_path, project, date_added, date_recorded, metadata)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    rec_id,
                    entry.title.strip(),
                    (entry.content or entry.title).strip(),
                    "note",
                    None,
                    entry.project,
                    _utc_now_str(),
                    date_val,
                    json.dumps({"entry_type": type_val}),
                ),
            )
        conn.execute(
            """
            INSERT INTO timeline (id, record_id, title, date, type, content, project)
            VALUES (?, ?, ?, ?, ?, ?, ?)
            """,
            (entry_id, rec_id, entry.title.strip(), date_val, type_val, entry.content, entry.project),
        )
        conn.commit()

    return TimelineEntry(
        id=entry_id,
        record_id=rec_id,
        title=entry.title.strip(),
        date=date_val,
        type=type_val,
        content=entry.content,
        project=entry.project,
    )


@app.get("/timeline/", response_model=List[TimelineEntry])
async def list_timeline(project: Optional[str] = None):
    """List dated timeline entries, optionally filtered by project."""
    query = """
        SELECT t.id, t.record_id, t.title, t.date, t.type, t.content,
               COALESCE(t.project, r.project) AS project
        FROM timeline t
        LEFT JOIN records r ON t.record_id = r.id
    """
    params: List[Any] = []
    if project and project.strip() and project.strip().lower() != "all projects":
        query += " WHERE COALESCE(t.project, r.project) = ?"
        params.append(project.strip())

    query += " ORDER BY t.date DESC, t.id DESC"

    with get_connection() as conn:
        rows = conn.execute(query, tuple(params)).fetchall()

    return [
        TimelineEntry(
            id=r["id"],
            record_id=r["record_id"],
            title=r["title"],
            date=r["date"],
            type=r["type"],
            content=r["content"],
            project=r["project"],
        )
        for r in rows
    ]


@app.post("/demo/import")
async def import_demo_dataset():
    """Explicitly import the fictional Project Mercury sample dataset (idempotent)."""
    demo_records = [
        {
            "id": "demo-rec-001",
            "title": "Meeting Decision - Q1 ETL Pipeline Selection",
            "content": (
                "During the Q1 architecture review on 2024-02-15, Alice (Tech Lead), Bob (Systems Architect), "
                "and Carol (Product Owner) evaluated three ingestion options for IoT telemetry. "
                "The team adopted the streaming ETL pipeline because it offered the best performance-to-cost ratio "
                "and avoided batch overnight delays. Legacy nightly cron scripts were deprecated."
            ),
            "source_type": "note",
            "project": "Project Mercury",
            "date_recorded": "2024-02-15",
            "entry_type": "decision",
        },
        {
            "id": "demo-rec-002",
            "title": "Technical Report - Telemetry Latency & Retry Policy",
            "content": (
                "The streaming ETL pipeline has three stages: extraction every 30 seconds from edge sensors, "
                "normalization with outlier filtering, and central database loading. "
                "Measured end-to-end latency is under 5 seconds from sensor reading to database entry. "
                "If a sensor node disconnects, exponential backoff retries up to 5 times before raising an alert."
            ),
            "source_type": "note",
            "project": "Project Mercury",
            "date_recorded": "2024-03-01",
            "entry_type": "update",
        },
        {
            "id": "demo-rec-003",
            "title": "Project Update - Q2 Expansion & Anomaly Detection",
            "content": (
                "Following the Q1 ETL rollout, the Q2 roadmap expands sensor coverage to 50 additional factory nodes "
                "and deploys an anomaly detection classifier with the operations team. "
                "Ops sign-off is scheduled after two weeks of shadow-mode validation."
            ),
            "source_type": "note",
            "project": "Project Mercury",
            "date_recorded": "2024-03-15",
            "entry_type": "meeting",
        },
        {
            "id": "demo-rec-004",
            "title": "Postmortem - Auth Token Cache Timeout",
            "content": (
                "On 2024-01-20, Project Atlas experienced intermittent 401 errors because the Redis auth cache TTL "
                "expired before token refresh. Resolution: increased cache margin by 5 minutes and added circuit-breaker "
                "logging so stale tokens are refreshed proactively."
            ),
            "source_type": "note",
            "project": "Project Atlas",
            "date_recorded": "2024-01-20",
            "entry_type": "decision",
        },
        {
            "id": "demo-rec-005",
            "title": "Thermal Bracket & Caliper Spec (Rev B)",
            "content": (
                "[Page 1]\nScope: Brake caliper bracket assembly for Project Orion EV drivetrain.\n"
                "[Page 2]\nBaseline material: 6061-T6 aluminum chosen for a 1.4 kg weight reduction over steel.\n"
                "[Page 3]\nThermal simulation shows peak caliper radiant heat reaches 210 C under repeated braking.\n"
                "[Page 4]\nPending issue: Caliper bracket requires a stainless thermal shield before track sign-off.\n"
                "[Page 5]\nOwner: Kavya (Mechanical Lead). Target CAD update deadline: 2024-04-22."
            ),
            "source_type": "pdf",
            "project": "Project Orion",
            "date_recorded": "2024-04-05",
            "entry_type": "update",
        },
        {
            "id": "demo-rec-006",
            "title": "Vendor Quote Comparison - Battery Enclosure",
            "content": (
                "[Sheet: Quotes]\nVendor A: $420/unit, 4-week lead time, IP67 gasket included.\n"
                "Vendor B: $365/unit, 7-week lead time, gasket sold separately.\n"
                "Decision: Selected Vendor A to protect the Q2 prototype build schedule despite higher unit cost."
            ),
            "source_type": "spreadsheet",
            "project": "Project Orion",
            "date_recorded": "2024-04-08",
            "entry_type": "decision",
        },
        {
            "id": "demo-rec-007",
            "title": "Q2 Architecture Review Slides - Telemetry Storage",
            "content": (
                "[Slide 1]\nTelemetry Storage Review — Project Mercury.\n"
                "[Slide 2]\nInitial Q1 plan used PostgreSQL for all raw sensor rows.\n"
                "[Slide 3]\nUpdated Decision: Migrate high-frequency raw sensor time-series to ClickHouse due to 10x faster range queries; keep PostgreSQL for metadata."
            ),
            "source_type": "presentation",
            "project": "Project Mercury",
            "date_recorded": "2024-04-12",
            "entry_type": "decision",
        },
        {
            "id": "demo-rec-008",
            "title": "Security Audit Checklist - API Gateway",
            "content": (
                "Findings from internal API review on Project Atlas:\n"
                "1. Rate limiting enabled at 120 req/min per workspace.\n"
                "2. Unresolved risk: Webhook signature verification for legacy partner endpoints is still pending."
            ),
            "source_type": "document",
            "project": "Project Atlas",
            "date_recorded": "2024-04-14",
            "entry_type": "update",
        },
        {
            "id": "demo-rec-009",
            "title": "Field Test Log - Sensor Node Firmware v2.3",
            "content": (
                "2024-04-16 Field Test Summary (Project Mercury): Tested 12 factory nodes under intermittent Wi-Fi.\n"
                "Buffer persisted 45 minutes of readings locally with zero packet loss after reconnect.\n"
                "Open issue: Watchdog timer rebooted node #7 twice during OTA flash; log capture pending."
            ),
            "source_type": "txt",
            "project": "Project Mercury",
            "date_recorded": "2024-04-16",
            "entry_type": "update",
        },
        {
            "id": "demo-rec-010",
            "title": "Customer Onboarding Runbook",
            "content": (
                "Standard onboarding steps for Project Atlas enterprise workspaces:\n"
                "- Provision SSO metadata and verify SAML assertion expiry.\n"
                "- Run smoke test on /health and /questions/ before handoff.\n"
                "- Owner: DevOps On-Call (rotation weekly)."
            ),
            "source_type": "document",
            "project": "Project Atlas",
            "date_recorded": "2024-04-18",
            "entry_type": "meeting",
        },
        {
            "id": "demo-rec-011",
            "title": "Battery Cooling Harness Change Notice",
            "content": (
                "Change Notice CN-44 (Project Orion): Rerouted coolant return hose 18 mm clear of the rear harness clip "
                "after vibration testing showed minor chafing on prototype #2. Harness clip supplier update pending."
            ),
            "source_type": "note",
            "project": "Project Orion",
            "date_recorded": "2024-04-20",
            "entry_type": "update",
        },
        {
            "id": "demo-rec-012",
            "title": "Weekly Engineering Sync - Release Readiness",
            "content": (
                "Cross-project sync (2024-04-22):\n"
                "- Project Mercury: Shadow-mode anomaly classifier reached 96.4% precision; ready for Ops sign-off.\n"
                "- Project Atlas: Circuit-breaker reduced 401 auth errors to zero over 30 days.\n"
                "- Project Orion: Waiting on thermal shield CAD revision before track test."
            ),
            "source_type": "note",
            "project": "Project Mercury",
            "date_recorded": "2024-04-22",
            "entry_type": "meeting",
        },
    ]

    imported = 0
    with get_connection() as conn:
        for item in demo_records:
            exists = conn.execute("SELECT 1 FROM records WHERE id = ?", (item["id"],)).fetchone()
            if exists:
                continue
            imported += 1
            date_added = _utc_now_str()
            conn.execute(
                """
                INSERT INTO records (id, title, content, source_type, source_path, project, date_added, date_recorded, metadata)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    item["id"],
                    item["title"],
                    item["content"],
                    item["source_type"],
                    None,
                    item["project"],
                    date_added,
                    item["date_recorded"],
                    json.dumps({"demo": True}),
                ),
            )
            conn.execute(
                """
                INSERT INTO timeline (id, record_id, title, date, type, content, project)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    f"demo-tl-{item['id']}",
                    item["id"],
                    item["title"],
                    item["date_recorded"],
                    item["entry_type"],
                    item["content"][:240],
                    item["project"],
                ),
            )
        conn.commit()

    return {"imported": imported, "total_demo_records": len(demo_records)}


if __name__ == "__main__":
    import uvicorn

    port = int(os.getenv("PORT", "8000"))
    uvicorn.run(app, host="0.0.0.0", port=port)
