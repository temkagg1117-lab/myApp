# VoiceFlow AI v1.1 — Flutter Android application

**F.CSM317 Мобайл программчлал | Оюутны код: B242270046**

Figma Make prototype: https://www.figma.com/make/zCnyQJQF6oqQQFC1yinllX/VoiceFlow-AI-App

> Android-first Flutter source. This ZIP does not contain Flutter-generated `android/`, `ios/`, or `web/` platform folders; create those on YOUR computer with `flutter create`. It is not a compiled APK. Flutter SDK is unavailable in the authoring environment: `flutter analyze`, `flutter pub get`, widget tests and physical-device tests MUST be run on your machine. Node backend passed `node --check`; Dart bracket structure was checked, which is NOT a compiler test.


## ШИНЭ: Хурлын бичлэг → Текст → Цэгцэлсэн тэмдэглэл → TTS

**Home → Хурлын бичлэг** цэсээр MP3/M4A/WAV импортлох, эсвэл шууд микрофоноор бичиж,
OpenAI Whisper STT-ээр текст болгоно. AI цэгцлэлт нь уншихад ойлгомжтой бичвэр болон
шийдвэр/хийх ажил бүхий хурлын тэмдэглэл гаргана. Үр дүнг засварлаж SQLite-д хадгалж,
Android TTS-ээр уншуулж болно. **Firebase шаардлагагүй**, харин **Node meeting_server**, 
өөрийн API түлхүүр, интернет болон бичлэг илгээх зөвшөөрөл шаардлагатай.

Дэлгэрэнгүй Windows/Android тохиргоо: **[`docs/meeting_transcription_setup.md`](docs/meeting_transcription_setup.md)**.

## 1. Шууд ажиллуулах — Windows / Android

Өмнөх v0.2 төслийг эхлээд backup хийнэ. ZIP-ийг задалж, `voiceflow_ai_flutter` хавтсыг VS Code-д нээнэ. **Шинэ ZIP доторх lib болон pubspec-г хуучин төслийнхтэй холихгүй байх нь найдвартай.**

```powershell
cd 'C:\path\to\voiceflow_ai_flutter'
flutter create --platforms=android .
powershell -ExecutionPolicy Bypass -File .\tool\setup_android.ps1
flutter pub get
flutter analyze
flutter devices
flutter run
```

Хэрэв `flutter run` олон төхөөрөмж санал болговол утсаа сонгох буюу `flutter run -d DEVICE_ID` ажиллуулна.

⚠️ PDF / OCR / recording plugins нь **Android/iOS native** зориулалттай. Chrome web-ийн TTS болон OCR функцүүдийн дэмжлэг энэ эх кодод баталгаажаагүй. Android утсаар тестлэнэ.

### Android build асуудлууд

- `Android SDK`: `flutter doctor -v` шалга.
- ML Kit OCR: Android `minSdk` 23+ шаарддаг; `android/app/build.gradle.kts`-ийн `minSdk`-г шалга.
- NDK install errors: Android Studio → SDK Manager → SDK Tools → NDK (Side by side) суулгаж, plugin-ийн шаардсан хувилбартай тохируул. Байгаагүй NDK хувилбарыг таамгаар `ndkVersion` болгохгүй.
- `RECORD_AUDIO` ба `CAMERA` permission: setup script нь AndroidManifest-д нэмнэ. Бичлэг болон камерын runtime permission-ийг plugin хүснэ.
- `flutter create` ажиллуулахад одоогийн `lib/` файл өөрчлөгдсөн эсэхийг шалга. `flutter create --overwrite` бүү ашигла.

## 2. Яг одоо ажиллах зориулалттай функцүүд

| Бүлэг | Хэрэгжилт | Хязгаар |
|---|---|---|
| Onboarding, Home, Profile, Settings | Flutter Material 3, Mongolian | UI код; device QA шаардлагатай |
| Text → Speech | `flutter_tts` OS хоолой, хурд/pitch, pause/resume, highlight | Монгол хоолой төхөөрөмжид суусан эсэхээс хамаарна |
| TXT импорт | Local decode, preview, edit | UTF-8/Latin-1 fallback |
| PDF импорт | Syncfusion-ийн `PdfTextExtractor` | Зураг хэлбэрийн PDF текст гаргахгүй |
| OCR зураг | Camera/gallery + ML Kit text recognition | Монгол кирилл дэмжлэг баталгаагүй; засварлах боломжтой |
| Library | SQLite database + CRUD + ангилал + favorites | SQLite нь offline бодит өгөгдлийн сан |
| Listening history | хадгалах, харах, устгах | Бодит сонссон секунд хэмжихгүй |
| Local voice recording | microphone, play, share, delete | AI клонд автоматаар хувиргахгүй |
| Audio export | native TTS `synthesizeToFile`, share | Төхөөрөмжийн TTS engine-ийн file export дэмжлэгээс хамаарна |
| Firebase Auth | Email/password registration/login/reset | Firebase төсөл тохируулсны дараа |
| Firestore | хэрэглэгч тус бүрийн documents collection, sync | Firebase config + security rules шаардлагатай |
| Optional AI voice | Firebase-authenticated Node server + external API | Өөрийн API key, Firebase Admin, сервер хост шаардлагатай |

### SQLite мэдээллийн сан шалгах (Firebase шаардлагагүй)

App дотор `Library → Save → Edit → Delete` нь SQLite-ийн `documents` хүснэгтэд ажиллана. Android Studio → **App Inspection → Database Inspector** цэсээр ажиллаж байгаа төхөөрөмжийн `voiceflow_ai.db`-г нээгээд:

```sql
SELECT user_scope, id, title, category, favorite, created_at
FROM documents ORDER BY updated_at DESC;
```

Хуучин VoiceFlow v0.2 SharedPreferences-д байсан зочны бичвэрийг эхний асаалтад SQLite руу нэг удаа шилжүүлнэ.

## 3. Firebase тохируулах (бие даалтын өгөгдлийн сан)

Үүнийг хэрэглэгчийн өөрийн Firebase бүртгэлээс хийх шаардлагатай. Бид Firebase project, API key, эрхийг өөрсдөө үүсгээгүй.

1. https://console.firebase.google.com/ → шинэ Firebase Project: `voiceflow-ai-<unique>`.
2. Authentication → Sign-in method → **Email/Password** Enable.
3. Firestore Database → Create database; production mode сонгох.
4. Firebase CLI ба FlutterFire CLI суулга (`npm install -g firebase-tools`, `dart pub global activate flutterfire_cli`), нэвтрэх (`firebase login`).
5. Flutter төслийн root дотор `flutterfire configure` ажиллуулаад Android package-ийг сонго. Энэ команд Firebase native тохиргооны файл болон `lib/firebase_options.dart` үүсгэнэ.
6. FlutterFire Android-т тохируулсан native `google-services.json` ашиглагдах үед `Firebase.initializeApp()` default нээгдэх боломжтой. Хэрэв `Firebase not initialized` хэвээр байвал `lib/services/auth_service.dart` дотор:
   - `import '../firebase_options.dart';` нэм.
   - `await Firebase.initializeApp();` → `await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);` гэж соль.
7. Firestore → Rules дотор `config/firestore.rules` файлыг paste хийж **Publish**.
8. `flutter run` → Profile → Register. Cloud sync-аас өмнө нэвтэрсэн хэрэглэгч бүр тусдаа SQLite сан ашиглана.
9. Firebase console → Firestore → `users/{uid}/documents/{docId}` дотор хадгалсан баримтаа шалга.

**АНХААР:** Guest mode-ийн өмнө нь хадгалсан материал Firebase аккаунтад автоматаар upload болохгүй. Энэ нь бусдын төхөөрөмжийн мэдээллийг санамсаргүй синк хийхээс хамгаалж байгаа. Signed-in үед үүсгэсэн материал Firebase-д илгээгдэнэ.

## 4. AI Voice Cloning (зөвхөн өөрийн, зөвшөөрөлтэй хоолой)

`server/` дотор ElevenLabs-ийн боломжит REST API-тай холбогдох **optional server implementation** байна. Функц идэвхгүй бол local recording хэвийн ажиллана. Монгол хэлний voice-cloning чанар, API endpoint-ийн одоогийн нийцэмжийг үйлчилгээ үзүүлэгчийн албан ёсны документацаар баталгаажуулж тестлэнэ; амжилттай ажилласан гэж урьдчилан зарлахгүй.

**Node server setup:**

```powershell
cd server
copy .env.example .env
npm install
# .env дотор ELEVENLABS_API_KEY, FIREBASE_PROJECT_ID тохируул.
# Firebase service account-ийн замыг GOOGLE_APPLICATION_CREDENTIALS-д тохируул.
$env:GOOGLE_APPLICATION_CREDENTIALS='C:\secrets\firebase-admin.json'
npm start
```

Backend HTTPS хаягтай болсон үед Flutter-г дараах маягаар асаана:

```powershell
flutter run -d DEVICE_ID --dart-define=VOICEFLOW_API_BASE_URL=https://YOUR_BACKEND_HOST
```

1. Firebase дээр нэвтэр.
2. **Миний хоолой** → consent → local recording.
3. **AI хоолой үүсгэх** → cloud upload тусдаа зөвшөөрөл → server provider-д дамжуулна.
4. Text Editor → AI voice сонго → AI аудио үүсгэх → MP3 сонсож share хийх.
5. My Voice → provider-side voice profile устгах.

**Аюулгүй байдал:** API key-г Flutter-д бүү хий. Firebase service-account JSON файлыг Git-д бүү оруул. Сервер endpoint public хүрээнд байрлуулбал TLS, rate limit, мониторинг, provider pricing policy-г нэмж шалга. Дуу хоолой зөвхөн эзний зөвшөөрөлтэй; бусдын хоолойг хуулбарлахгүй.

## 5. Code structure

```
lib/
  main.dart                         # App initialization, theme, account switching
  core/theme.dart                   # Figma design tokens
  models/document.dart              # Local and Firestore document serialization
  services/
    auth_service.dart               # Firebase Auth
    library_service.dart            # SQLite CRUD + Firestore synchronization
    local_database.dart             # SQL schema, data access, migration
    history_service.dart            # Per-user listening history
    import_service.dart             # PDF/TXT, image OCR
    tts_service.dart                # Native speech + optional local audio synthesis
    recording_service.dart          # Local microphone recording
    cloud_voice_service.dart        # Optional Firebase-authorized AI voice API
  screens/
    app_shell.dart                   # Home/Library/Editor/Player/History/Profile/Settings
    auth_screen.dart                # Email/password login/register
    onboarding_screen.dart          # Three onboarding steps
    recording_screen.dart           # Consent, recording, replay, deletion, optional cloud
  widgets/voice_widgets.dart        # Voice logo, wave, section headings
config/firestore.rules
server/                             # Optional self-hosted AI provider proxy
```

## 6. Шалгах команд

```powershell
flutter pub get
flutter analyze
flutter test
flutter run -d DEVICE_ID
flutter build apk --debug
```

APK үүсвэл `build/app/outputs/flutter-apk/app-debug.apk` файлд байна. Эндээс APK-ийг урьдчилан build хийгээгүй.

## 7. Хязгаарлалт (хамгаалалтад үнэн зөв хэлэх)

- Android дээрх бодит compilation, microphone / OCR / Firebase connection tests энэ орчинд хийгдээгүй.
- Монгол `mn-MN` offline TTS нь төхөөрөмжийн суулгасан voice-оос хамаарна.
- ML Kit default Latin OCR нь Монгол кириллийг найдвартай таних баталгаагүй.
- Скан зурагтай PDF-г OCR хийх тусдаа page image renderer шаардлагатай.
- `synthesizeToFile` эцсийн өргөтгөл/формат нь Android engine болон OS-аас хамаарна.
- MP3 cloud voice ба provider-side cloning нь зөвхөн хувийн сервер болон API эрхээр ажиллана, төслийн кодод эрх оруулаагүй.
- Cloud history нь Firestore-д синк хийхгүй; зөвхөн материалыг cloud-д хадгална.
- Текст урт бол Том материалын хэмжээ, SQLite болон cloud storage зардлыг анхаар.

## 8. Тайлан, постер, тест

- `docs/` — шаардлага, гар ажиллагааны test checklist, хамгаалалтын тайлбар.
- Төслийн хамт `VoiceFlow_AI_Report.docx` болон `VoiceFlow_AI_A3_Poster.pdf` дагалдана.
- Тайлангийн бодит төхөөрөмжийн screenshot хэсэгт гараар хийсэн device screenshots-ийг нэмж оруулж байж эцэслэн хамгаална.
