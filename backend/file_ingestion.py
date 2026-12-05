"""Bounded extraction of searchable content from documents, images and media."""
import importlib.util
import io
import os
import shutil
import subprocess
import sys
import tempfile
import zipfile
from pathlib import Path

TEXT = set('txt md markdown json jsonl xml html htm yaml yml log ini cfg toml sql py js ts tsx jsx dart java c cpp h hpp cs go rs sh ps1 css srt vtt tex'.split())
GROUPS = {
    'pdf': ['pdf'],
    'document': ['docx', 'doc', 'odt', 'rtf'],
    'spreadsheet': ['xlsx', 'xls', 'ods', 'csv', 'tsv'],
    'presentation': ['pptx', 'ppt', 'odp'],
    'image': ['png', 'jpg', 'jpeg', 'webp', 'bmp', 'tif', 'tiff', 'gif'],
    'audio': ['mp3', 'wav', 'm4a', 'aac', 'ogg', 'flac', 'opus', 'wma'],
    'video': ['mp4', 'mov', 'mkv', 'webm', 'avi', 'mpeg', 'mpg', 'm4v'],
    'txt': sorted(TEXT),
}
MAX_BYTES = 50 * 1024 * 1024
MAX_TEXT = 2_000_000
MAX_PAGES = 50

class ExtractionError(ValueError):
    pass

class ExtractionUnavailable(ExtractionError):
    pass

def source_type(filename):
    ext = Path(filename).suffix.lower().lstrip('.')
    for group, extensions in GROUPS.items():
        if ext in extensions:
            return group
    raise ExtractionError('This format has no readable-content extractor. Choose a document, image, audio, video, or text/code file.')

def _run(args, timeout=90):
    try:
        return subprocess.run(args, check=True, capture_output=True, timeout=timeout).stdout
    except FileNotFoundError as exc:
        raise ExtractionUnavailable(f'{Path(args[0]).name} is not installed on the backend. Use the supplied Docker deployment.') from exc
    except subprocess.TimeoutExpired as exc:
        raise ExtractionError('File processing timed out. Try a smaller file or shorter recording.') from exc
    except subprocess.CalledProcessError as exc:
        raise ExtractionError('Cannot process this file. It may be damaged, encrypted, or missing a readable track.') from exc

def _check_zip(raw):
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        if len(z.infolist()) > 10000 or sum(i.file_size for i in z.infolist()) > 50 * 1024 * 1024:
            raise ExtractionError('Office document expands beyond the 50 MB processing limit.')

def _ocr(image):
    import pytesseract
    if not shutil.which('tesseract'):
        raise ExtractionUnavailable('Image/scanned PDF OCR requires Tesseract on the backend. Use the supplied Docker deployment.')
    return pytesseract.image_to_string(image, lang=os.getenv('OCR_LANGUAGES', 'eng'), timeout=30)

def _pdf(raw):
    from pypdf import PdfReader
    reader = PdfReader(io.BytesIO(raw))
    if reader.is_encrypted:
        raise ExtractionError('Password-protected PDFs must be unlocked before upload.')
    if len(reader.pages) > MAX_PAGES:
        raise ExtractionError('PDF limit is 50 pages. Split this document before uploading.')
    parts = []
    for index, page in enumerate(reader.pages):
        text = page.extract_text() or ''
        if not text.strip():
            import pypdfium2 as pdfium
            with pdfium.PdfDocument(raw) as pdf:
                p = pdf[index]
                try:
                    width, height = p.get_size()
                    if width * height * 4 > 25_000_000:
                        raise ExtractionError('PDF page exceeds the OCR image-size limit.')
                    bitmap = p.render(scale=2)
                    try:
                        text = _ocr(bitmap.to_pil())
                    finally:
                        bitmap.close()
                finally:
                    p.close()
        parts.append(f'[Page {index + 1}]\n{text}')
    # Page labels alone must not make an empty PDF appear searchable.
    if not any(part.split('\n', 1)[1].strip() for part in parts):
        return ''
    return '\n\n'.join(parts)

def _office(raw, ext):
    _check_zip(raw)
    if ext == 'docx':
        from docx import Document
        doc = Document(io.BytesIO(raw))
        return '\n'.join([p.text for p in doc.paragraphs] + [' | '.join(c.text for c in row.cells) for table in doc.tables for row in table.rows])
    if ext == 'xlsx':
        from openpyxl import load_workbook
        workbook = load_workbook(io.BytesIO(raw), read_only=True, data_only=False)
        try:
            lines = []
            size = 0
            for sheet in workbook:
                sheet_lines = []
                for row in sheet.iter_rows(values_only=True):
                    line = ' | '.join(str(v) if v is not None else '' for v in row)
                    if not any(v is not None and str(v).strip() for v in row):
                        continue
                    size += len(line)
                    if size > MAX_TEXT:
                        raise ExtractionError('Spreadsheet exceeds the searchable-text limit.')
                    sheet_lines.append(line)
                if sheet_lines:
                    lines.extend([f'[Sheet: {sheet.title}]', *sheet_lines])
            return '\n'.join(lines)
        finally:
            workbook.close()
    if ext == 'pptx':
        from pptx import Presentation
        deck = Presentation(io.BytesIO(raw))
        parts = []
        for i, slide in enumerate(deck.slides):
            text = [shape.text for shape in slide.shapes if shape.has_text_frame]
            for shape in slide.shapes:
                if shape.has_table:
                    text.extend(' | '.join(c.text for c in row.cells) for row in shape.table.rows)
            if any(t.strip() for t in text):
                parts.append(f'[Slide {i + 1}]\n' + '\n'.join(text))
        return '\n\n'.join(parts)
    from defusedxml import ElementTree
    with zipfile.ZipFile(io.BytesIO(raw)) as z:
        xml = ElementTree.fromstring(z.read('content.xml'))
        # Paragraph tags retain boundaries without duplicating nested text.
        return '\n'.join(''.join(n.itertext()) for n in xml.iter() if n.tag.endswith(('}p', '}h')))

def _legacy(raw, ext):
    if ext == 'xls':
        import xlrd
        wb = xlrd.open_workbook(file_contents=raw)
        return '\n'.join(f'[Sheet: {sheet.name}]\n' + '\n'.join(' | '.join(str(v) for v in sheet.row_values(i)) for i in range(sheet.nrows)) for sheet in wb.sheets())
    target = {'doc': 'docx', 'ppt': 'pptx'}[ext]
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / f'input.{ext}'
        source.write_bytes(raw)
        _run(['libreoffice', '-env:UserInstallation=file://' + directory + '/profile', '--headless', '--convert-to', target, '--outdir', directory, str(source)])
        converted = source.with_suffix('.' + target)
        if not converted.exists():
            raise ExtractionError('Legacy Office conversion failed. Export to DOCX or PPTX and upload again.')
        return _office(converted.read_bytes(), target)

def transcriber_available():
    return importlib.util.find_spec('faster_whisper') is not None


def format_availability():
    available = {ext: True for values in GROUPS.values() for ext in values}
    for ext in ('doc', 'ppt'):
        available[ext] = bool(shutil.which('libreoffice'))
    for ext in GROUPS['image']:
        available[ext] = bool(shutil.which('tesseract'))
    media_ready = bool(shutil.which('ffmpeg') and shutil.which('ffprobe') and transcriber_available())
    for ext in GROUPS['audio'] + GROUPS['video']:
        available[ext] = media_ready
    return available


def _media(raw, ext):
    if not transcriber_available():
        raise ExtractionUnavailable('Audio/video speech extraction is not enabled on this free backend. Upload a TXT/SRT transcript, or configure the optional media runtime.')
    with tempfile.TemporaryDirectory() as directory:
        source = Path(directory) / f'input.{ext}'
        source.write_bytes(raw)
        allowed = ['-protocol_whitelist', 'file,pipe', '-format_whitelist', 'mov,mp3,wav,flac,ogg,aac,matroska,avi,asf,mpeg,mpegts']
        duration = _run(['ffprobe', *allowed, '-v', 'error', '-show_entries', 'format=duration', '-of', 'default=noprint_wrappers=1:nokey=1', str(source)], timeout=15)
        try:
            seconds = float(duration)
        except ValueError as exc:
            raise ExtractionError('Cannot determine recording duration.') from exc
        import math
        if not math.isfinite(seconds) or not 0 < seconds <= 600:
            raise ExtractionError('Audio/video limit is 10 minutes. Split this recording before uploading.')
        audio = Path(directory) / 'speech.wav'
        _run(['ffmpeg', '-nostdin', '-v', 'error', *allowed, '-i', str(source), '-map', '0:a:0', '-vn', '-ac', '1', '-ar', '16000', str(audio)])
        # Separate process bounds model execution and releases its memory after each file.
        return _run([sys.executable, str(Path(__file__).with_name('transcribe_media.py')), str(audio)], timeout=180).decode('utf-8')

def extract_file(raw, filename):
    group = source_type(filename)
    ext = Path(filename).suffix.lower().lstrip('.')
    if not raw or len(raw) > MAX_BYTES:
        raise ExtractionError('Upload must be non-empty and no larger than 50 MB.')
    try:
        if group == 'txt' or ext in ('csv', 'tsv'):
            if b'\x00' in raw[:8192] and not raw.startswith((b'\xff\xfe', b'\xfe\xff')):
                raise ExtractionError('This is binary data, not a readable text file.')
            text = raw.decode('utf-16' if raw.startswith((b'\xff\xfe', b'\xfe\xff')) else 'utf-8-sig')
            if ext in ('html', 'htm', 'xml'):
                from bs4 import BeautifulSoup
                soup = BeautifulSoup(text, 'html.parser')
                for tag in soup(['script', 'style']):
                    tag.decompose()
                text = soup.get_text(' ', strip=True)
        elif group == 'pdf':
            text = _pdf(raw)
        elif ext in ('doc', 'ppt', 'xls'):
            text = _legacy(raw, ext)
        elif ext == 'rtf':
            from striprtf.striprtf import rtf_to_text
            text = rtf_to_text(raw.decode('latin-1'))
        elif group in ('document', 'spreadsheet', 'presentation'):
            text = _office(raw, ext)
        elif group == 'image':
            from PIL import Image, ImageOps
            with Image.open(io.BytesIO(raw)) as image:
                if image.width * image.height > 25_000_000:
                    raise ExtractionError('Image exceeds the 25 megapixel processing limit.')
                text = _ocr(ImageOps.exif_transpose(image).convert('RGB'))
        else:
            text = _media(raw, ext)
    except ExtractionError:
        raise
    except ImportError as exc:
        raise ExtractionUnavailable('The file extractor dependency is missing. Install backend/requirements.txt.') from exc
    except Exception as exc:
        raise ExtractionError('Cannot read this file. It may be damaged, encrypted, or use an unsupported encoding.') from exc
    text = text.strip()
    if not text:
        raise ExtractionError('No readable text or speech found. This file was not added to search.')
    if len(text) > MAX_TEXT:
        raise ExtractionError('Extracted text exceeds the 2 million character limit. Split the file.')
    return text, group, {'original_extension': ext, 'extraction_method': 'speech_to_text' if group in ('audio', 'video') else 'ocr' if group == 'image' else 'document_text'}
