"""Isolated CPU transcription worker. Model is preloaded in the Docker image."""
import os
import sys
from faster_whisper import WhisperModel

if __name__ == '__main__':
    model = WhisperModel(os.getenv('WHISPER_MODEL', '/opt/whisper-tiny'), device='cpu', compute_type='int8', cpu_threads=2)
    segments, _ = model.transcribe(sys.argv[1], beam_size=1, vad_filter=True)
    transcript = '\n'.join(f'[{s.start:.1f}s–{s.end:.1f}s] {s.text.strip()}' for s in segments if s.text.strip())
    sys.stdout.write(transcript)
