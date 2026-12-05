FROM python:3.12-slim
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1 WHISPER_MODEL=/opt/whisper-tiny OCR_LANGUAGES=eng+tam+hin
RUN apt-get update && apt-get install -y --no-install-recommends ffmpeg libgomp1 tesseract-ocr tesseract-ocr-tam tesseract-ocr-hin libreoffice-writer libreoffice-impress && rm -rf /var/lib/apt/lists/*
WORKDIR /app
COPY requirements*.txt ./
RUN pip install --no-cache-dir -r requirements-media.txt
RUN python -c "from faster_whisper.utils import download_model; download_model('tiny', output_dir='/opt/whisper-tiny')"
COPY . .
CMD ["sh", "-c", "exec uvicorn app:app --host 0.0.0.0 --port ${PORT:-8000}"]
