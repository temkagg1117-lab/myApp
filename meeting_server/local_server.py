"""VoiceFlow AI meeting STT: entirely local faster-whisper on Windows.

API contract is intentionally identical to v1.1's Node/OpenAI backend:
POST /api/meeting/transcribe -> {rawText, cleanText, minutesText, warning}
"""
from __future__ import annotations

import os
import tempfile
import threading
from pathlib import Path
from typing import Callable

from dotenv import load_dotenv
from fastapi import FastAPI, File, Form, Header, HTTPException, UploadFile
from fastapi.responses import JSONResponse

from text_processing import format_segments, optional_ollama, rule_cleanup

ROOT = Path(__file__).resolve().parent
load_dotenv(ROOT / ".env")
MAX_AUDIO_BYTES = 24_000_000
ALLOWED = {"mp3", "mp4", "mpeg", "mpga", "m4a", "wav", "webm"}
MODEL_NAMES = {"tiny", "base", "small", "medium", "large-v3", "turbo"}
_model = None
_model_config = None
_model_lock = threading.Lock()


def _model_settings() -> tuple[str, str, str]:
    model_name = os.getenv("WHISPER_MODEL", "small").strip()
    if model_name not in MODEL_NAMES:
        raise RuntimeError("WHISPER_MODEL зөвшөөрөгдсөн утга биш. tiny/base/small/medium/large-v3/turbo сонго.")
    device = os.getenv("WHISPER_DEVICE", "cpu").strip()
    compute = os.getenv("WHISPER_COMPUTE_TYPE", "int8").strip()
    if device not in {"cpu", "cuda"}:
        raise RuntimeError("WHISPER_DEVICE cpu эсвэл cuda байна.")
    if compute not in {"int8", "float16", "float32"}:
        raise RuntimeError("WHISPER_COMPUTE_TYPE int8/float16/float32 байна.")
    return model_name, device, compute


def _get_model():
    global _model, _model_config
    config = _model_settings()
    if _model is None or _model_config != config:
        # Lazy import: health endpoint and unit tests do not need the heavy model.
        from faster_whisper import WhisperModel
        _model = WhisperModel(config[0], device=config[1], compute_type=config[2], local_files_only=True)
        _model_config = config
    return _model


def transcribe_with_whisper(audio_path: Path, language: str) -> list[dict]:
    with _model_lock:
        model = _get_model()
        segments, _info = model.transcribe(
            str(audio_path), language=None if language == "auto" else language,
            beam_size=5, vad_filter=True, condition_on_previous_text=False,
        )
        # Iteration performs the actual inference; lock protects the model.
        return [{"start": float(s.start), "end": float(s.end), "text": s.text}
                for s in segments]


def create_app(transcriber: Callable[[Path, str], list[dict]] | None = None) -> FastAPI:
    app = FastAPI(title="VoiceFlow AI Local Meeting STT", docs_url=None, redoc_url=None)
    app.state.transcriber = transcriber or transcribe_with_whisper

    @app.middleware("http")
    async def no_store(request, call_next):
        response = await call_next(request)
        response.headers["Cache-Control"] = "no-store"
        return response

    @app.get("/health")
    def health():
        return {"status": "ok", "service": "meeting-transcription",
                "backend": "faster-whisper-local", "model": os.getenv("WHISPER_MODEL", "small"),
                "modelLoaded": _model is not None,
                "cleanupMode": os.getenv("CLEANUP_MODE", "rules")}

    @app.post("/api/meeting/transcribe")
    def transcribe(audio: UploadFile | None = File(default=None),
                   consent: str = Form(default="false"), language: str = Form(default="auto"),
                   x_voiceflow_token: str | None = Header(default=None)):
        expected_token = os.getenv("MEETING_API_TOKEN", "")
        if expected_token and x_voiceflow_token != expected_token:
            raise HTTPException(status_code=401, detail="Серверийн нэвтрэх токен буруу байна.")
        if consent != "true":
            raise HTTPException(status_code=400, detail="Бичлэгийг Windows компьютерт боловсруулахаар илгээх зөвшөөрөл шаардлагатай.")
        if audio is None or not audio.filename:
            raise HTTPException(status_code=400, detail="Аудио файл сонгоно уу.")
        ext = Path(audio.filename).suffix.lower().lstrip(".")
        if ext not in ALLOWED:
            raise HTTPException(status_code=400, detail="Зөвхөн MP3, M4A, MP4, WAV, WEBM дэмжинэ.")
        if language not in {"mn", "en", "auto"}:
            raise HTTPException(status_code=400, detail="Хэл mn, en, auto байна.")
        with tempfile.TemporaryDirectory(prefix="voiceflow_stt_") as directory:
            audio_path = Path(directory) / ("meeting." + ext)
            size = 0
            try:
                with audio_path.open("wb") as out:
                    while chunk := audio.file.read(1024 * 1024):
                        size += len(chunk)
                        if size > MAX_AUDIO_BYTES:
                            raise HTTPException(status_code=413, detail="Бичлэг 24 MB-аас их байна. Шахах эсвэл хэсэглэнэ үү.")
                        out.write(chunk)
            finally:
                audio.file.close()
            if size == 0:
                raise HTTPException(status_code=400, detail="Аудио файл хоосон байна.")
            try:
                segments = app.state.transcriber(audio_path, language)
            except Exception as exc:
                # Never return internal file paths, user audio or traceback to phone.
                print(f"Local STT error: {type(exc).__name__}", flush=True)
                raise HTTPException(status_code=503,
                    detail="Локал Whisper ажилласангүй. Загвар татагдсан эсэх, Python/CPU/RAM болон аудио форматыг шалгана уу.") from exc
        raw, _ = format_segments(segments)
        if not raw:
            raise HTTPException(status_code=422, detail="Бичлэгээс яриа танигдсангүй. Хэл болон бичлэгийн чанарыг шалгана уу.")
        clean, minutes, warning = rule_cleanup(segments)
        if os.getenv("CLEANUP_MODE", "rules").strip().lower() == "ollama":
            try:
                clean, minutes = optional_ollama(raw)
                warning = "Локал AI-аар цэгцэлсэн. Нэр, тоо, шийдвэр, хугацааг эх бичлэгтэй тулгаж шалгана уу."
            except Exception:
                warning = "Ollama цэгцлэлт боломжгүй тул локал дүрмээр боловсруулсан. Эх бичлэгтэй тулгаж шалгана уу."
        return {"rawText": raw, "cleanText": clean, "minutesText": minutes, "warning": warning}

    @app.exception_handler(HTTPException)
    async def friendly_error(_request, exc: HTTPException):
        return JSONResponse(status_code=exc.status_code, content={"error": str(exc.detail)})

    return app


app = create_app()

if __name__ == "__main__":
    import uvicorn
    host = os.getenv("HOST", "127.0.0.1")
    port = int(os.getenv("PORT", "8081"))
    if host not in {"127.0.0.1", "localhost", "::1"} and not os.getenv("MEETING_API_TOKEN"):
        raise SystemExit("Гаднын сүлжээнд сервер нээх бол MEETING_API_TOKEN шаардлагатай. Демо-д HOST=127.0.0.1 ашигла.")
    print(f"VoiceFlow LOCAL faster-whisper server listening on {host}:{port} (no OpenAI API)", flush=True)
    uvicorn.run(app, host=host, port=port, access_log=False)
