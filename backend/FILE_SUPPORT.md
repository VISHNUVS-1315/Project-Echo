# Searchable file ingestion

Uploads are extracted before saving a record. The stored text (or speech transcript) is used by Q&A, source citations, timeline and related-knowledge discovery. Extension matching is case-insensitive. `GET /file-formats/` returns the supported registry and limits.

| Group | Supported formats | Extraction |
|---|---|---|
| PDF | PDF | Embedded text, with OCR for pages without text |
| Documents | DOCX, DOC, ODT, RTF | Paragraphs and tables; DOC converted by LibreOffice |
| Spreadsheets | XLSX, XLS, ODS, CSV, TSV | Sheet names and cell values/formulas; CSV/TSV parsed as text |
| Presentations | PPTX, PPT, ODP | Slide text and tables; PPT converted by LibreOffice |
| Images | PNG, JPG/JPEG, WEBP, BMP, TIFF, GIF | Tesseract OCR of the first image/frame |
| Audio | MP3, WAV, M4A, AAC, OGG, FLAC, OPUS, WMA | FFmpeg audio conversion, then local multilingual Whisper transcription |
| Video | MP4, MOV, MKV, WEBM, AVI, MPEG/MPG, M4V | Speech track transcription; visual events and silent video are not described |
| Text/data/code | TXT, MD, JSON/JSONL, XML, HTML, YAML, logs, source files, SRT/VTT and more | UTF-8/UTF-16 text; script/style removed from HTML |

This is a defined set of readable formats, not a claim that every binary format can be searched. Executables, encrypted files, archives, CAD binaries and other formats without an extractor are rejected with a clear message. Image-only Office slides/documents require export to scanned PDF or image for OCR. No external image/voice API receives uploaded files.

## Limits and deployment

- Maximum 50 MB per upload; 50 PDF pages; 25 megapixels per OCR image/page; 2 million extracted characters; 10 minutes per recording.
- Multimedia processing can take several minutes. Flutter upload waits up to six minutes. One extraction runs at a time on each API process to limit memory pressure.
- `backend/Dockerfile` installs FFmpeg, Tesseract (English/Tamil/Hindi), LibreOffice and Python parsers, and predownloads the multilingual Whisper tiny model during image build. OCR languages use `OCR_LANGUAGES`; speech model path uses `WHISPER_MODEL`.
- Build/run locally: `docker build -t recall-files backend` then `docker run --rm -p 8000:8000 -v recall-data:/data -e ECHO_DB_PATH=/data/echo.db -e ECHO_UPLOAD_DIR=/data/uploads recall-files`.
- `render-files.yaml` is a separate Docker-service blueprint with a persistent disk and a 2 GB compute plan. It is not deployed automatically by this change. Review plan cost before creating it, then point clients at its URL. The existing `render.yaml` is preserved; no existing records are migrated to the new service automatically.
- Native Python deployments can parse ordinary Office/text files after installing requirements. OCR, legacy Office and media additionally require the native executables and model. Missing extraction capabilities return HTTP 503 instead of pretending ingestion succeeded.
- Existing backend authorization limitations still apply: do not place private organizational data on an openly accessible endpoint.

## Verification

`python -m pytest backend/tests -q` creates DOCX/XLSX/PPTX, OpenDocument and RTF fixtures, runs real image and scanned-PDF OCR when Tesseract is installed, verifies actual FFmpeg demux with a mocked transcription worker, and checks type-scoped Q&A. These tests do not establish real Whisper recognition accuracy or validate every listed container/legacy Office variant. Test real recordings and representative DOC/PPT/XLS files in the Docker runtime before production use.

## Free deployment profile

The existing Render native Python free service installs requirements.txt, which omits the local speech-model engine. Plain-text PDF, modern Office, spreadsheet and text/code ingestion work without native executables. OCR and legacy DOC/PPT require installed native tools; local audio/video transcription requires requirements-media.txt, FFmpeg and a model. GET /file-formats/ reports available_extensions for the actual server. Missing features return a clear 503 error. Free service storage is ephemeral and may reset after restarts/redeploys. No generative AI API key is bundled or provisioned; until one is configured, answers use the labelled search-only fallback.
