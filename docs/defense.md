# VoiceFlow AI — Бие даалтын хамгаалалт

## 90 секундийн танилцуулга
VoiceFlow AI нь оюутнуудад хичээлийн материал уншихын зэрэгцээ сонсож суралцах боломж олгодог Flutter гар утасны апп. Хэрэглэгч текст, PDF/TXT файл болон зурагнаас таньсан бичвэр оруулж, төхөөрөмжийн TTS engine ашиглан дуу хоолойгоор сонсоно. Материалуудыг ангилалтайгаар хадгалах, засах, дуртайд нэмэх, устгах боломжтой. Хэрэглэгчийн мэдээллийг зочин үед локал, Firebase бүртгэлтэй үед Firestore-д хадгалахаар загварчилсан. Хувийн хоолойн бичлэгийг төхөөрөмжид хадгалж, optional серверээр зөвшөөрөлтэй AI voice хувилбар үүсгэх суурьтай.

## Demo дараалал
1. Home → Шинээр үүсгэх → Текст оруулах.
2. Монгол/English хэл сонгох → төхөөрөмжийн `languageAvailable`-ийг шалгах; шаардлагатай voice байхгүй бол хязгаарлалтыг тайлбарлах.
3. Дуу хоолойгоор уншуулах → тоглуулах, түр зогсоох, өгүүлбэр алгасах, progress.
4. Санд хадгалах → Library → засварлах/дуртайд/устгах.
5. PDF/TXT импорт → текст preview → save → play.
6. Camera/gallery OCR → англи/латин текст жишээгээр таних, засах; кириллийн хязгаарлалтыг хэлэх.
7. My Voice → consent → record → play → delete.
8. Profile → Firebase register/login → Firestore collection-оо Firebase Console дээр батлах.
9. Settings → Light/Dark/System; logout → guest-local data isolation.

## Багшийн түгээмэл асуултууд
- TTS гэж юу вэ? Текстийг синтезлэн яриа гаргадаг технологи.
- Flutter-ийн давуу тал юу вэ? Нэг кодын сууриар Android/iOS UI, Dart хэлний typed код.
- Firebase ямар үүрэгтэй вэ? Authentication ба хэрэглэгчийн тусгаарлагдсан cloud document CRUD.
- StatefulWidget гэж юу вэ? Дэлгэцийн mutable state-ийг удирдах widget.
- Guest ба cloud ялгаа? Guest SQLite хадгалалт, sign-in SQLite + Firestore sync, cross-account data leakage-ээс хамгаалсан namespace.
- PDF хэрхэн ажилладаг вэ? Syncfusion PDF текст ялгалт, скан зураг PDF-д OCR шаардлагатай.
- OCR-ийн хязгаар? ML Kit default Latin script нь Монгол кириллийг баталгаатай танихгүй.
- AI voice cloning үнэхээр ажиллаж байна уу? Зөвхөн сервер/API-г тохируулсны дараа; одоогоор төхөөрөмжийн бичлэг бодитоор хийдэг, provider integration code бэлэн боловч үйлчилгээний тест шаардлагатай.
- Өгөгдлийн аюулгүй байдал? Firestore uid-scoped rules, backend Firebase token шалгалт, cloud upload-д зөвшөөрөл.

## Багшид өгөгдлийн сан шууд харуулах SQL
Android Studio → App Inspection → Database Inspector → voiceflow_ai.db → `SELECT * FROM documents;`. Шинэ материал нэмсний дараа нэг мөр нэмэгдэж, Edit/Delete хийсний дараа өөрчлөлт харагдана. Энэ нь Firebase бүртгэлгүйгээр database шаардлагыг хангана.
