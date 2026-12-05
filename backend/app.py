"""Project Echo Backend - AI Organizational Memory App"""

import os
import asyncio
from io import BytesIO
import re
from pathlib import Path
from typing import List, Optional, Dict, Any
from datetime import datetime

from fastapi import FastAPI, HTTPException, UploadFile, File, Form
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel
import sqlite3
import json
import uuid

# --- Database Setup ---

DB_PATH = Path(os.getenv("ECHO_DB_PATH", str(Path(__file__).parent / "database" / "echo.db")))
MAX_UPLOAD_BYTES = 8 * 1024 * 1024

def init_db():
    """Initialize SQLite database with required tables."""
    DB_PATH.parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(DB_PATH))
    cursor = conn.cursor()
    
    cursor.execute("""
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
    """)
    
    cursor.execute("""
        CREATE TABLE IF NOT EXISTS timeline (
            id TEXT PRIMARY KEY,
            record_id TEXT NOT NULL,
            title TEXT NOT NULL,
            date TEXT NOT NULL,
            type TEXT NOT NULL,
            content TEXT,
            FOREIGN KEY (record_id) REFERENCES records(id)
        )
    """)
    
    cursor.execute("""
        CREATE INDEX IF NOT EXISTS idx_records_project ON records(project)
    """)
    
    cursor.execute("""
        CREATE INDEX IF NOT EXISTS idx_records_date ON records(date_added)
    """)
    
    cursor.execute("""
        CREATE INDEX IF NOT EXISTS idx_timeline_record ON timeline(record_id)
    """)
    
    conn.commit()
    conn.close()

init_db()

# --- Pydantic Models ---

class RecordBase(BaseModel):
    title: str
    content: str
    source_type: str  # "note", "txt", "pdf"
    source_path: Optional[str] = None
    project: Optional[str] = None
    date_recorded: Optional[str] = None
    metadata: Optional[Dict[str, Any]] = {}

class RecordCreate(RecordBase):
    pass

class Record(RecordBase):
    id: str
    date_added: str
    
    class Config:
        from_attributes = True

class TimelineEntry(BaseModel):
    id: str
    record_id: str
    title: str
    date: str
    type: str  # "decision", "meeting", "update"
    content: Optional[str] = None

class QuestionRequest(BaseModel):
    question: str
    project: Optional[str] = None

class AnswerResponse(BaseModel):
    answer: str
    references: List[Dict[str, Any]]
    search_only: bool = False
    insufficient_evidence: bool = False

# --- FastAPI App ---

app = FastAPI(title="Project Echo Backend", version="0.1.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=False,
    allow_methods=["*"],
    allow_headers=["*"],
)

# --- Helper Functions ---

def normalize_text(text: str) -> str:
    """Normalize text for full-text search."""
    return re.sub(r'\s+', ' ', text.lower().strip())

# --- Database Operations ---

def db_execute(query: str, params: tuple = None):
    """Execute a database query."""
    conn = sqlite3.connect(str(DB_PATH))
    cursor = conn.cursor()
    if params:
        cursor.execute(query, params)
    else:
        cursor.execute(query)
    conn.commit()
    return cursor

def db_fetch_one(query: str, params: tuple = None):
    """Fetch one row from database."""
    conn = sqlite3.connect(str(DB_PATH))
    cursor = conn.cursor()
    if params:
        cursor.execute(query, params)
    else:
        cursor.execute(query)
    result = cursor.fetchone()
    conn.close()
    return result

def db_fetch_all(query: str, params: tuple = None):
    """Fetch all rows from database."""
    conn = sqlite3.connect(str(DB_PATH))
    cursor = conn.cursor()
    if params:
        cursor.execute(query, params)
    else:
        cursor.execute(query)
    results = cursor.fetchall()
    conn.close()
    return results

# --- API Routes ---

@app.get("/")
async def root():
    return {"message": "Project Echo Backend is running"}

@app.get("/health")
async def health():
    return {"status": "healthy"}

@app.post("/records/", response_model=Record)
async def create_record(record: RecordCreate):
    """Create a new knowledge record."""
    record_id = str(uuid.uuid4())
    date_added = datetime.utcnow().strftime("%Y-%m-%d %H:%M:%S")
    
    content = record.content

    metadata = {
        "source_type": record.source_type,
        "source_path": record.source_path,
        "project": record.project,
    }
    
    db_execute(
        """INSERT INTO records 
           (id, title, content, source_type, source_path, project, date_added, date_recorded, metadata)
           VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?)""",
        (record_id, record.title, content, record.source_type, 
         record.source_path, record.project, date_added, 
         record.date_recorded, json.dumps(metadata) if metadata else None)
    )
    
    # Add to timeline
    timeline_id = str(uuid.uuid4())
    db_execute(
        """INSERT INTO timeline 
           (id, record_id, title, date, type, content)
           VALUES (?, ?, ?, ?, ?, ?)""",
        (timeline_id, record_id, record.title, date_added, "update", record.content[:200])
    )
    
    return Record(
        id=record_id,
        title=record.title,
        content=content,
        source_type=record.source_type,
        source_path=record.source_path,
        project=record.project,
        date_added=date_added,
        date_recorded=record.date_recorded,
        metadata=metadata
    )

@app.get("/records/", response_model=List[Record])
async def list_records(project: Optional[str] = None):
    """List all knowledge records, optionally filtered by project."""
    query = "SELECT id, title, content, source_type, source_path, project, date_added, date_recorded, metadata FROM records"
    params = []
    
    if project:
        query += " WHERE project = ?"
        params.append(project)
    
    query += " ORDER BY date_added DESC"
    
    rows = db_fetch_all(query, tuple(params))
    
    records = []
    for row in rows:
        record_id, title, content, source_type, source_path, project, date_added, date_recorded, metadata_json = row
        metadata = json.loads(metadata_json) if metadata_json else {}
        records.append(Record(
            id=record_id,
            title=title,
            content=content,
            source_type=source_type,
            source_path=source_path,
            project=project,
            date_added=date_added,
            date_recorded=date_recorded,
            metadata=metadata
        ))
    
    return records

@app.get("/records/{record_id}", response_model=Record)
async def get_record(record_id: str):
    """Get a specific record by ID."""
    row = db_fetch_one(
        "SELECT id, title, content, source_type, source_path, project, date_added, date_recorded, metadata FROM records WHERE id = ?",
        (record_id,)
    )
    
    if not row:
        raise HTTPException(status_code=404, detail="Record not found")
    
    record_id_db, title, content, source_type, source_path, project, date_added, date_recorded, metadata_json = row
    metadata = json.loads(metadata_json) if metadata_json else {}
    
    return Record(
        id=record_id_db,
        title=title,
        content=content,
        source_type=source_type,
        source_path=source_path,
        project=project,
        date_added=date_added,
        date_recorded=date_recorded,
        metadata=metadata
    )

@app.post("/questions/", response_model=AnswerResponse)
async def ask_question(question_req: QuestionRequest):
    """Ask a question and get an answer with references."""
    project_filter = question_req.project
    
    # Search for relevant records
    search_query = normalize_text(question_req.question)
    
    # Search in records content
    if project_filter:
        rows = db_fetch_all(
            "SELECT id, title, content, source_type, source_path, project, date_added, date_recorded, metadata FROM records WHERE project = ?",
            (project_filter,)
        )
    else:
        rows = db_fetch_all(
            "SELECT id, title, content, source_type, source_path, project, date_added, date_recorded, metadata FROM records"
        )
    
    # Simple relevance scoring based on keyword overlap
    question_words = set(search_query.split())
    
    relevant_records = []
    for row in rows:
        record_id, title, content, source_type, source_path, project, date_added, date_recorded, metadata_json = row
        metadata = json.loads(metadata_json) if metadata_json else {}
        
        record_text = normalize_text(title + " " + (content or ""))
        record_words = set(record_text.split())
        
        if not question_words.isdisjoint(record_words):
            # Calculate overlap score
            overlap = len(question_words.intersection(record_words))
            score = overlap / max(len(question_words), 1)
            relevant_records.append((score, record_id, title, content, source_type, source_path, project, metadata))
    
    # Sort by relevance score (descending)
    relevant_records.sort(key=lambda x: x[0], reverse=True)
    
    # Take top records
    top_records = relevant_records[:5]
    
    if not top_records:
        return AnswerResponse(
            answer="I couldn't find any relevant records to answer your question. Try adding more project records or refining your question.",
            references=[],
            search_only=True,
            insufficient_evidence=True
        )
    
    # Build answer from relevant passages
    answer_parts = []
    references = []
    
    for score, record_id, title, content, source_type, source_path, project, metadata in top_records:
        # Use the most relevant parts of the content
        if content:
            # Find sentences that contain question keywords
            sentences = re.split(r'[.!?]', content)
            relevant_sentences = []
            
            for sentence in sentences:
                sentence_normalized = normalize_text(sentence)
                if question_words and not set(sentence_normalized.split()).isdisjoint(question_words):
                    relevant_sentences.append(sentence.strip())
                elif not question_words:
                    # If no specific question words, just use first few sentences
                    if len(relevant_sentences) < 2:
                        relevant_sentences.append(sentence.strip())
            
            if relevant_sentences:
                answer_parts.append(f"From '{title}': {' '.join(relevant_sentences[:3])}")
                references.append({
                    "record_id": record_id,
                    "title": title,
                    "source_type": source_type,
                    "source_path": source_path,
                    "project": project,
                    "snippet": relevant_sentences[0][:200] + "..." if relevant_sentences[0] else "",
                })
    
    # Build the answer
    if answer_parts:
        answer = "Based on your project records:\n\n" + "\n\n".join(answer_parts)
    else:
        answer = "I found relevant records but couldn't extract specific passages matching your question. The records may contain related information."
    
    return AnswerResponse(
        answer=answer,
        references=references,
        search_only=False,
        insufficient_evidence=False
    )

@app.post("/timeline/", response_model=TimelineEntry)
async def add_timeline_entry(entry: TimelineEntry):
    """Add a timeline entry (decision, meeting, update)."""
    db_execute(
        """INSERT INTO timeline 
           (id, record_id, title, date, type, content)
           VALUES (?, ?, ?, ?, ?, ?)""",
        (entry.id, entry.record_id, entry.title, entry.date, entry.type, entry.content)
    )
    return entry

@app.get("/timeline/", response_model=List[TimelineEntry])
async def list_timeline(project: Optional[str] = None):
    """List timeline entries, optionally filtered by project."""
    query = "SELECT id, record_id, title, date, type, content FROM timeline ORDER BY date"
    params = []
    
    if project:
        # Join with records to filter by project
        query = """SELECT t.id, t.record_id, t.title, t.date, t.type, t.content 
                   FROM timeline t 
                   JOIN records r ON t.record_id = r.id 
                   WHERE r.project = ?
                   ORDER BY t.date"""
        params.append(project)
    
    rows = db_fetch_all(query, tuple(params))
    
    entries = []
    for row in rows:
        entry_id, record_id, title, date, type_, content = row
        entries.append(TimelineEntry(
            id=entry_id,
            record_id=record_id,
            title=title,
            date=date,
            type=type_,
            content=content
        ))
    
    return entries

# --- File Upload Endpoint ---

@app.post("/upload/", response_model=Record, status_code=201)
async def upload_file(
    project: Optional[str] = Form(None),
    title: str = Form(...),
    file: UploadFile = File(...),
):
    """Extract text from a TXT or PDF upload and save a knowledge record."""
    suffix = Path(file.filename or "").suffix.lower()
    if suffix not in {".txt", ".pdf"}:
        raise HTTPException(status_code=415, detail="Upload a TXT or PDF file.")
    try:
        content = await file.read(MAX_UPLOAD_BYTES + 1)
    finally:
        await file.close()
    if len(content) > MAX_UPLOAD_BYTES:
        raise HTTPException(status_code=413, detail="File exceeds the 8 MiB limit.")
    if suffix == ".pdf":
        from pdfminer.high_level import extract_text
        from pdfminer.pdfexceptions import PDFException

        try:
            extracted = await asyncio.to_thread(extract_text, BytesIO(content))
        except (PDFException, ValueError) as error:
            raise HTTPException(status_code=422, detail="Could not read this PDF.") from error
    else:
        extracted = content.decode("utf-8-sig", errors="replace")
    if not extracted.strip():
        raise HTTPException(status_code=422, detail="The file has no extractable text.")
    return await create_record(RecordCreate(
        title=title,
        content=extracted.strip(),
        source_type=suffix.lstrip("."),
        project=project,
    ))


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(app, host="0.0.0.0", port=8000)