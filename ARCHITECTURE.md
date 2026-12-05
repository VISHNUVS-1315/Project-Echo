# Recall (Project Echo) — Architecture & AI Design

## System Architecture

```mermaid
flowchart LR
    U["Flutter Client (Android / Web / Desktop)"] -->|"REST + Multipart HTTP (BASE_URL)"| API["FastAPI Backend (backend/app.py)"]
    API -->|"Transactional SQL"| DB[("SQLite DB (records + timeline)")]
    API -->|"Raw Uploads"| FS[("Uploads Storage (TXT / PDF)")]
    API -->|"Chunking + BM25/TF-IDF"| RET["Hybrid Passage Retriever (backend/retrieval.py)"]
    RET -->|"Top-k Passages + History"| AI["AI Provider Layer (backend/ai_provider.py)"]
    AI -->|"Adaptation Labs / Gemini"| LLM["Live LLM Endpoint"]
    AI -->|"Unavailable / No Key"| FB["Search-Only Fallback (Labeled)"]
```

## Core Data Flow
1. **Ingestion (`POST /records/`, `POST /upload/`)**:
   - Notes, UTF-8 `.txt` files, and text-based `.pdf` files (`pypdf.PdfReader`) are validated and extracted.
   - Within a single SQLite transaction, the backend inserts the record into `records` and a corresponding dated entry into `timeline`.
   - **Forgotten Knowledge Discovery**: `find_forgotten_knowledge()` compares the new record against existing historical records and surfaces relevant past lessons with source links.
2. **Retrieval & Q&A (`POST /questions/`)**:
   - `chunk_text()` splits documents into ~480-character sentence-aligned passages.
   - `build_contextual_query()` blends the current question with recent conversation `history` so follow-up questions (e.g., *"What happened after that?"*) resolve prior context.
   - `retrieve_passages()` scores passages using BM25-inspired TF-IDF with title boosting and requires meaningful direct term overlap so unrelated queries return `insufficient_evidence = true`.
3. **Grounded Generation (`backend/ai_provider.py`)**:
   - Treats all retrieved passages strictly as untrusted evidence (prompt-injection resistant system prompt).
   - Requires inline source citations (`[Record Title]`) and explicit insufficient-evidence reporting.
   - Supports **Adaptation Labs** (when `ADAPTATION_LABS_API_KEY`, `ADAPTATION_LABS_BASE_URL`, and `ADAPTATION_LABS_MODEL` are configured) or **Google Gemini** (`GEMINI_API_KEY` / `gemini-3.5-flash-lite`), and cleanly falls back to `search_only = true` when no live provider is available.

## Cloud & Storage Operations (Render)
- **Blueprint**: `render.yaml` defines a Python web service (`uvicorn app:app --host 0.0.0.0 --port $PORT`) with health check `/health`.
- **Persistence**: `ECHO_DB_PATH=/var/data/echo.db` and `ECHO_UPLOAD_DIR=/var/data/uploads` map to a 1 GB Render persistent disk so records survive restarts and redeploys.
- **Resource & Cost**: Single-worker FastAPI + SQLite + lightweight BM25/TF-IDF retrieval uses <150 MB RAM with zero external vector-DB cost, scaling vertically on a single Render instance or horizontally by swapping SQLite for managed Postgres/pgvector if multi-instance concurrency is needed.
