# VoiceFlow AI v1.2 — Windows дээр үнэгүй faster-whisper

## Юу өөрчлөгдсөн бэ?

v1.1-ийн **OpenAI API ашигладаг Node серверийг** Windows дээр ажилладаг **Python + faster-whisper** серверээр сольсон. Flutter-ийн HTTP API болон `rawText`, `cleanText`, `minutesText`, `warning` JSON бүтэц хэвээр. SQLite, Editor, Android TTS хэвээр.

```text
Samsung Android (Flutter)
  → USB adb reverse tcp:8081
  → Windows Python FastAPI localhost:8081
  → faster-whisper (Монгол/Англи, локал CPU)
  → Эх текст + цэгцэлсэн текст + хурлын тэмдэглэл
  → Flutter Editor / SQLite Library / Android TTS
```

**OpenAI API түлхүүр, кредит, Firebase, ElevenLabs шаардлагагүй.** Эхний удаа Whisper загвар татахад интернэт хэрэгтэй; дараагийн танилт Windows компьютер дээр локал явагдана. Бичлэг нь утаснаас Windows компьютер руу USB-ээр дамжина, гадаад AI API-д илгээгдэхгүй. Хурлын оролцогчдоос зөвшөөрөл авна.

## Windows 11 / PowerShell 5.1 дээр суулгах

**Шаардлага:** Python **3.11 эсвэл 3.12 (64-bit)**, Flutter, USB debugging-тэй Android утас. Python 3.13 суусан байсан ч Python 3.11-ийг зэрэгцүүлэн суулгаж болно. `py -0p` командаар суусан хувилбарыг харна.

**PowerShell #1 — нэг удаагийн суулгалт:**

```powershell
cd C:\Users\Gg_4_e\voiceflow_ai_flutter
py -0p
powershell -ExecutionPolicy Bypass -File .\tool\setup_local_whisper.ps1
```

`small` multilingual загвар анх татагдана (ойролцоогоор хэдэн зуун MB). CPU, RAM багатай бол илүү хурдан `base` загварыг сонго:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\setup_local_whisper.ps1 -Model base
```

Монгол хэлний нарийвчлал ихэвчлэн `small` загварт илүү сайн, `base` нь хурдан. Татаж дуусмагц:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\start_meeting_server.ps1
```

Энэ цонхыг **хаахгүй**. Хуучин Node сервер 8081 порт дээр ажиллаж байвал `Ctrl+C` дарж зогсоо. Одоо `npm start` шаардлагагүй. Хүсвэл шинэ `meeting_server/index.js` нь Python серверийг эхлүүлдэг болсон.

**PowerShell #2 — холболт:**

```powershell
Invoke-RestMethod http://127.0.0.1:8081/health
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" reverse tcp:8081 tcp:8081
& "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" reverse --list
```

`health` хариунд `backend: faster-whisper-local` харагдана. `modelLoaded: false` бол эхний аудио боловсруулалт хүртэл загвар RAM-д ачаалагдаагүй гэсэн үг; алдаа биш.

Аппын хуучин build дотор зөвхөн UI текст болон timeout өөрчлөгдсөн тул шинэчилж ажиллуулахыг зөвлөе:

```powershell
powershell -ExecutionPolicy Bypass -File .\tool\run_android_meeting.ps1
```

Хэрэв зөвхөн Python серверийг сольсон бол Flutter аппын HTTP API ижил учраас хуучин апп мөн ажиллах боломжтой, гэхдээ UI-д "гадаад API" гэсэн хуучин тайлбар харагдана.

## Апп дотор турших

1. Home → Хурлын бичлэг → MP3/M4A/WAV сонгох (24 MB хүртэл) эсвэл бичлэг хийх.
2. Хэлээ `Монгол` болгох. Windows компьютер руу бичлэг дамжуулах зөвшөөрлийг чагтлах.
3. `Текст болгох, цэгцлэх` → `Эх текст`, `Цэгцэлсэн`, `Хурлын тэмдэглэл` гэсэн 3 таб гарна.
4. Алдааг гараар засах → `Миний санд хадгалах (SQLite)` → `Дуугаар уншуулах (TTS)`.

**Чухал:** Монгол хэлний TTS хоолой утсан дээр суусан байх ёстой. Whisper нь Монгол яриаг таньсан ч Android TTS Монгол хэлээр уншихгүй байж болно. Энэ нь STT-ээс тусдаа.

## Цэгцлэх 2 сонголт

- **Анхдагч `CLEANUP_MODE=rules`**: API, нэмэлт AI загвар шаардахгүй. Whisper-ийн цэг тэмдгийг хадгалж, догол мөрөөр хуваана; хурлын шийдвэр/хийх ажилтай холбоотой өгүүлбэрүүдийг эх текстээс *хуулж* ангилна. Жинхэнэ AI редактор шиг алдааг утгаар нь засахгүй.
- **Нэмэлт `CLEANUP_MODE=ollama`**: Хэрэв Windows дээр Ollama суулгаж, локал загвар татсан бол өгүүлбэр, тэмдэглэлийг илүү сайн цэгцэлж болно. Жишээ: `ollama pull qwen2.5:3b`, `ollama serve`. `.env` дотор `CLEANUP_MODE=ollama`, `OLLAMA_MODEL=qwen2.5:3b` гэж тохируулж серверээ restart хий. Ollama боломжгүй бол дүрмийн горим руу автоматаар шилжинэ. Энэ горим ч интернет API төлбөргүй, гэхдээ нэмэлт RAM/CPU шаарддаг.

`meeting_server/.env`-ийн жишээ:

```dotenv
HOST=127.0.0.1
PORT=8081
WHISPER_MODEL=small
WHISPER_DEVICE=cpu
WHISPER_COMPUTE_TYPE=int8
CLEANUP_MODE=rules
```

**`OPENAI_API_KEY` хэрэггүй**. Хуучин `.env`-д байвал устгаж болно; локал сервер огт уншихгүй. `.env`-ийг GitHub-д бүү оруул.

## Туршилт ба асуудал шийдэх

```powershell
cd C:\Users\Gg_4_e\voiceflow_ai_flutter\meeting_server
.\.venv\Scripts\python.exe -m pip install -r requirements-test.txt
.\.venv\Scripts\python.exe -m pytest -q
```

- **Unable to connect:** Python сервер асаалттай эсэх, 8081 порт, `adb reverse` шалга.
- **Port already in use:** Хуучин Node серверийг `Ctrl+C`-ээр зогсоо.
- **Model download failed:** Интернэт, дискний зай шалга; setup-г дахин ажиллуул.
- **Python 3.11 not found:** Python 3.11 64-bit суулга; `py -0p` шалга.
- **Удаан:** `-Model base` сонго; 10–30 секундийн бичлэгээр эхэл. CPU small загвар урт хурлыг удаан боловсруулна.
- **API 429 insufficient_quota:** Энэ алдаа шинэ локал серверээс гарах ёсгүй. Хуучин Node процесс ажиллаж байгаа эсвэл утас өөр сервер рүү холбогдсон эсэхийг шалга. `/health`-д `backend: faster-whisper-local` байх ёстой.
- **Монгол TTS уншихгүй:** Утасны TTS engine-д Монгол хоолой суусан эсэхийг шалга. STT ажиллахад TTS хоолой шаардлагагүй.

Аюулгүй байдал: сервер зөвхөн `127.0.0.1` дээр ажиллана, аудиог Windows-ийн түр хавтсанд боловсруулаад устгана. Нийтийн сүлжээнд шууд нээж болохгүй. `HOST`-г өөрчилж нийтэд гаргах бол HTTPS, auth, access control шаардлагатай.
