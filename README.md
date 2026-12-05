# Recall (Project Echo) — AI Organizational Memory

Recall is an AI organizational memory application built with **Flutter** (Android, Web, Desktop) and **FastAPI** (Python + SQLite + hybrid passage retrieval + generative AI).

## Features
- **Overview**: Search entry, project collections, recent records, backend health indicator, and explicit sample dataset import (`Project Mercury` & `Project Atlas`).
- **All Documents**: Search and filter by project or source type (`Note`, `TXT`, `PDF`), with an original-source viewer dialog.
- **Ask Recall**: Natural-language Q&A and contextual follow-ups with clickable source citations, `Live AI` vs `Search-only fallback` badges, and explicit insufficient-evidence handling.
- **Project Memory**: Dated timeline of decisions, meetings, and updates linked to original records.
- **Add Knowledge**: Save notes or upload UTF-8 `.txt` and text-based `.pdf` files, with **Forgotten Knowledge Discovery** surfacing relevant past lessons.

## Setup & Run Instructions

### 1. Backend (FastAPI)
```powershell
cd backend
python -m venv venv
.\venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
# Edit .env with your GEMINI_API_KEY or Adaptation Labs credentials
python app.py
```
Verify health:
```powershell
curl http://127.0.0.1:8000/health
```
Run backend tests:
```powershell
python -m pytest backend/tests/test_backend.py -v
```

### 2. Flutter App
```powershell
cd app
flutter pub get
flutter analyze
flutter test
```

#### Build & Connectivity Configurations
- **Android Emulator** (host machine):
  ```powershell
  flutter build apk --release --dart-define=BASE_URL=http://10.0.2.2:8000
  ```
- **USB Android Phone** (with `adb reverse tcp:8000 tcp:8000`):
  ```powershell
  adb reverse tcp:8000 tcp:8000
  flutter build apk --release --dart-define=BASE_URL=http://127.0.0.1:8000
  ```
- **Cloud HTTPS Backend** (e.g. Render):
  ```powershell
  flutter build apk --release --dart-define=BASE_URL=https://<your-render-service>.onrender.com
  flutter build web --release --dart-define=BASE_URL=https://<your-render-service>.onrender.com
  ```

## Third-Party Libraries
- **Frontend**: `flutter`, `http`, `file_picker`, `cupertino_icons`
- **Backend**: `fastapi`, `uvicorn`, `pydantic`, `python-multipart`, `python-dotenv`, `httpx`, `pypdf`, `numpy`, `pytest`

## Documentation
- Architecture & AI Retrieval: [`ARCHITECTURE.md`](ARCHITECTURE.md)
- Demo Walkthrough: [`demo/walkthrough.md`](demo/walkthrough.md)
- Cloud Blueprint: [`render.yaml`](render.yaml)

## Expanded file support
Home has click-to-choose attachment categories, file-type search and AI selection. Documents, images, audio/video and code/data uploads are converted to searchable text. See [formats, limits and Docker deployment](backend/FILE_SUPPORT.md). The expanded runtime must be deployed before OCR/legacy Office/media features are available online.
