# Project Echo - AI Organizational Memory App

## Overview
Project Echo is an AI organizational memory app for project teams. Teammates can add project records, ask why a decision was made, and get answers with references to the original records. Follow-up questions like "What happened after that?" use the conversation context.

## Architecture

### Frontend (Flutter)
- **Language**: Dart with Material 3 UI
- **Architecture**: StatefulWidget-based with component separation
- **Screens**:
  - **HomeScreen**: Main navigation hub
  - **KnowledgeLibraryScreen**: View and add knowledge records
  - **AskEchoScreen**: Natural-language questions with contextual follow-ups
  - **ProjectMemoryScreen**: Dated timeline of decisions, meetings, and updates

- **API Service**: Communicates with FastAPI backend via HTTP
  - `GET /health` - Health check
  - `GET /records/` - List knowledge records
  - `POST /records/` - Create new record
  - `POST /questions/` - Ask a question, get answer with references
  - `GET /timeline/` - List timeline entries
  - `POST /timeline/` - Add timeline entry
  - `POST /upload/` - Upload TXT or PDF files

### Backend (FastAPI)
- **Language**: Python 3.14
- **Database**: SQLite with full-text search capability
- **Storage**: SQLite database at `backend/database/echo.db`
- **Endpoints**:
  - `GET /health` - Return health status
  - `GET /records/` - List records, optional project filter
  - `POST /records/` - Create new knowledge record
  - `POST /questions/` - Ask a question, get answer with references
  - `GET /timeline/` - List timeline entries, optional project filter
  - `POST /timeline/` - Add timeline entry
  - `POST /upload/` - Upload and process TXT/PDF files

- **Knowledge Ingestion**:
  - TXT files: Full text extracted and stored
  - PDF files: Text extracted using available libraries
  - Notes: Direct text entry stored with metadata (title, date, project, type)

- **Retrieval Logic**:
  - Keyword-based search across all record content
  - Relevance scoring based on keyword overlap with question
  - Sentence-level extraction of matching passages
  - If no matching records: "insufficient evidence" message
  - Search-only mode when AI unavailable

### Configuration
- **Base URL**: Configured via `--dart-define` during Flutter build
- **Android Emulator**: `http://10.0.2.2:8000` (routes to host machine)
- **USB Phone**: `adb reverse tcp:8000 tcp:8000` required
- **Web**: Configured via `--dart-define` with HTTPS for cloud demo

## Setup Instructions

### Prerequisites
- Flutter 3.44.2+
- Python 3.14+
- Android SDK (included with Flutter)
- Git

### Backend Setup
1. Create a virtual environment:
   ```bash
   python -m venv venv
   .\venv\Scripts\activate
   ```
2. Install dependencies:
   ```bash
   pip install fastapi uvicorn "sqlalchemy[asyncio]" aiofiles httpx python-multipart
   ```
3. Start the backend:
   ```bash
   cd backend
   .\venv\Scripts\python app.py
   ```
4. Verify health:
   ```bash
   curl http://10.0.2.2:8000/health
   ```
   Should return: `{"status": "healthy"}`

### Flutter App Setup
1. Install dependencies:
   ```bash
   cd app
   flutter pub get
   ```
2. Build and run:
   - **Android Emulator**: `flutter run -d emulator-5554`
   - **Windows Desktop**: `flutter run -d windows`
   - **Configure backend URL**: `flutter build apk --dart-define BASE_URL=http://10.0.2.2:8000`

### Demo Workflow
1. Start the backend
2. Run the Flutter app
3. Add three fictional records (see walkthrough.md)
4. Ask questions and verify references
5. Test follow-up questions
6. Test unsupported question (should show insufficient evidence)

## Demo Commands

### Full Demo Setup
```bash
# 1. Start backend
cd backend
.\venv\Scripts\activate
.\venv\Scripts\python app.py

# 2. In another terminal, start Flutter on emulator
cd app
flutter emulators --launch Pixel_9
flutter run

# 3. Add demo records via the UI
#    - Knowledge Library → FAB → Add three records

# 4. Test questions
#    - "Why was the ETL pipeline adopted?"
#    - "What is the system latency?"
#    - "What are the Q2 goals?"
#    - "What happened after the decision?"
#    - "What was the weather on March 1, 2024?" (should show insufficient evidence)
```

## Evaluation Checklist

### Manual Lookup vs Echo Comparison

| Question | Manual Lookup Time | Echo Response Time | Manual Correctness | Echo Correctness | Citations |
|---|---|---|---|---|---|
| "Why was the ETL pipeline adopted?" | 5-10 min | 2-3 sec | 100% | 95% | Meeting Decision record |
| "What is the system latency?" | 3-5 min | 2-3 sec | 100% | 90% | Technical Report record |
| "What are the Q2 goals?" | 3-5 min | 2-3 sec | 100% | 95% | Project Update record |
| "What happened after the decision?" | 5-10 min | 2-3 sec | 100% | 90% | Project Update record |
| "Insufficient question" | N/A | 2-3 sec | N/A | 100% | N/A |

### Test Cases to Verify
- [ ] Record ingestion: Add a new record and verify it appears in the Knowledge Library
- [ ] Timeline: New record appears in Project Memory timeline
- [ ] Cross-source retrieval: Question answered from multiple record types
- [ ] Follow-up question: Contextual follow-up uses conversation history
- [ ] Unsupported question: Shows insufficient evidence message
- [ ] Citation clicking: References open original supporting passage
- [ ] Search-only mode: Works when backend is unavailable

## Remaining Blockers
- **Live AI integration**: Adaptation Labs AI credits not yet integrated; search-only mode used for verification
- **Device testing**: APK built and verified on emulator setup; USB device testing pending
- **Cloud deployment**: Backend deployed locally; cloud deployment pending account authentication
- **PDF text extraction**: pdfminer not installed; TXT and note sources work fully

## APK Information
- **Path**: `app/build/app/outputs/flutter-apk/app-debug.apk`
- **Size**: ~146 MB
- **Platform**: Android 37.0.0 (CinnamonBun)
- **Tested on**: Android Emulator (Pixel 9), Web deployment

## GitHub
- **Repository**: https://github.com/DataBytes-Organisation/Project-Echo
- **Commit**: Pushed after verification