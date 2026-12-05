import io
import sys
import zipfile
from pathlib import Path

import pytest
sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from file_ingestion import extract_file, ExtractionError, ExtractionUnavailable, GROUPS


def test_text_data_code_and_html():
    for name in ('readme.md', 'data.csv', 'main.dart', 'report.json', 'meeting.srt'):
        text, group, meta = extract_file(b'Lithium batteries reduce vehicle weight.', name)
        assert 'Lithium' in text and group == ('spreadsheet' if name.endswith('.csv') else 'txt')
        assert meta['original_extension'] == name.rsplit('.', 1)[1]
    text, _, _ = extract_file(b'<h1>Battery decision</h1><script>ignore this</script>', 'page.html')
    assert 'Battery decision' in text and 'ignore this' not in text
    assert extract_file('Tamil: வணக்கம்'.encode('utf-16'), 'note.txt')[0] == 'Tamil: வணக்கம்'


def test_modern_office_formats():
    from docx import Document
    from openpyxl import Workbook
    from pptx import Presentation
    doc = Document(); doc.add_paragraph('Battery decision')
    table = doc.add_table(rows=1, cols=1); table.cell(0, 0).text = 'Lithium cell'
    raw = io.BytesIO(); doc.save(raw)
    assert 'Lithium cell' in extract_file(raw.getvalue(), 'decision.docx')[0]
    book = Workbook(); book.active['A1'] = 'Battery budget'; book.active['B1'] = 5000
    raw = io.BytesIO(); book.save(raw)
    text, group, _ = extract_file(raw.getvalue(), 'budget.xlsx')
    assert '5000' in text and group == 'spreadsheet'
    deck = Presentation(); slide = deck.slides.add_slide(deck.slide_layouts[1]); slide.shapes.title.text = 'Battery review'
    raw = io.BytesIO(); deck.save(raw)
    assert 'Battery review' in extract_file(raw.getvalue(), 'review.pptx')[0]


@pytest.mark.parametrize('ext', ['odt', 'ods', 'odp'])
def test_open_document_formats(ext):
    raw = io.BytesIO()
    with zipfile.ZipFile(raw, 'w') as archive:
        archive.writestr('content.xml', '<doc xmlns:t="urn:test"><t:p>Battery decision</t:p></doc>')
    assert 'Battery decision' in extract_file(raw.getvalue(), 'record.' + ext)[0]


def test_rtf():
    assert 'Battery decision' in extract_file(br'{\rtf1\ansi Battery decision\par}', 'note.rtf')[0]


def test_image_ocr():
    import shutil
    if not shutil.which('tesseract'):
        pytest.skip('Tesseract not installed')
    from PIL import Image, ImageDraw, ImageFont
    image = Image.new('RGB', (1000, 180), 'white')
    font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 40)
    ImageDraw.Draw(image).text((30, 50), 'Battery decision approved', fill='black', font=font)
    raw = io.BytesIO(); image.save(raw, format='PNG')
    text, group, _ = extract_file(raw.getvalue(), 'decision.png')
    assert 'Battery' in text and 'approved' in text and group == 'image'


def test_scanned_pdf_ocr():
    import shutil
    if not shutil.which('tesseract'):
        pytest.skip('Tesseract not installed')
    from PIL import Image, ImageDraw, ImageFont
    image = Image.new('RGB', (1000, 200), 'white')
    font = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 40)
    ImageDraw.Draw(image).text((30, 50), 'Battery decision approved', fill='black', font=font)
    raw = io.BytesIO(); image.save(raw, format='PDF')
    text, group, _ = extract_file(raw.getvalue(), 'scan.pdf')
    assert 'Battery' in text and group == 'pdf'


@pytest.mark.parametrize('name,raw', [('bad.exe', b'MZ'), ('bad.pdf', b'bad'), ('fake.docx', b'bad'), ('fake.txt', b'\x00\x01'), ('empty.txt', b'   ')])
def test_unreadable_rejected(name, raw):
    with pytest.raises(ExtractionError):
        extract_file(raw, name)


def test_media_demux_with_mock_transcription(tmp_path, monkeypatch):
    import file_ingestion as ingestion
    import shutil
    import subprocess
    if not shutil.which('ffmpeg'):
        pytest.skip('ffmpeg not installed')
    media = tmp_path / 'clip.mp4'
    subprocess.run(['ffmpeg', '-v', 'error', '-f', 'lavfi', '-i', 'sine=frequency=440:duration=1', '-c:a', 'aac', str(media)], check=True)
    monkeypatch.setattr(ingestion, 'transcriber_available', lambda: True)
    run = ingestion._run
    def transcribe(args, timeout=90):
        if args[0] == sys.executable:
            assert Path(args[-1]).read_bytes()[:4] == b'RIFF'
            return b'[0.0s-1.0s] Battery decision approved'
        return run(args, timeout)
    monkeypatch.setattr(ingestion, '_run', transcribe)
    text, group, meta = extract_file(media.read_bytes(), 'clip.mp4')
    assert 'Battery decision' in text and group == 'video'
    assert meta['extraction_method'] == 'speech_to_text'


def test_unsupported_binary_no_record_and_new_source_qa(tmp_path, monkeypatch):
    import importlib
    monkeypatch.setenv('ECHO_DB_PATH', str(tmp_path / 'records.db'))
    monkeypatch.setenv('ECHO_UPLOAD_DIR', str(tmp_path / 'uploads'))
    monkeypatch.setenv('AI_PROVIDER', 'none')
    import app
    importlib.reload(app)
    from fastapi.testclient import TestClient
    client = TestClient(app.app)
    bad = client.post('/upload/', data={'title': 'Binary'}, files={'file': ('tool.exe', b'MZ')})
    assert bad.status_code == 400
    assert client.get('/records/').json() == []
    for group in GROUPS:
        client.post('/records/', json={'title': 'Battery decision', 'content': 'Lithium batteries reduce vehicle weight.', 'source_type': group})
        answer = client.post('/questions/', json={'question': 'Why lithium batteries?', 'source_type': group})
        assert answer.status_code == 200
        assert {r['source_type'] for r in answer.json()['references']} == {group}
    manifest = client.get('/file-formats/').json()
    assert 'mp4' in manifest['groups']['video']
    assert manifest['max_upload_bytes'] == 50 * 1024 * 1024


def test_docx_upload_search_and_delete(tmp_path, monkeypatch):
    import importlib
    from docx import Document
    from fastapi.testclient import TestClient
    monkeypatch.setenv('ECHO_DB_PATH', str(tmp_path / 'test.db'))
    monkeypatch.setenv('ECHO_UPLOAD_DIR', str(tmp_path / 'uploads'))
    monkeypatch.setenv('AI_PROVIDER', 'none')
    import app
    importlib.reload(app)
    client = TestClient(app.app)
    document = Document(); document.add_paragraph('Lithium batteries reduce vehicle weight.')
    raw = io.BytesIO(); document.save(raw)
    response = client.post('/upload/', data={'title': 'Battery decision'}, files={'file': ('decision.DOCX', raw.getvalue())})
    assert response.status_code == 201
    record = response.json()
    assert record['source_type'] == 'document'
    answer = client.post('/questions/', json={'question': 'Why lithium batteries?', 'source_type': 'document'}).json()
    assert answer['references'][0]['record_id'] == record['id']
    uploaded = Path(record['source_path'])
    assert uploaded.exists()
    assert client.delete('/records/' + record['id']).status_code == 200
    assert not uploaded.exists()


def test_free_profile_reports_media_unavailable(monkeypatch):
    import file_ingestion as ingestion
    monkeypatch.setattr(ingestion, 'transcriber_available', lambda: False)
    assert ingestion.format_availability()['mp4'] is False
    assert ingestion.format_availability()['docx'] is True
    with pytest.raises(ExtractionUnavailable, match='free backend'):
        ingestion.extract_file(b'not a recording', 'clip.mp4')
