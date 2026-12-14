# F.CSM317 шаардлага ба VoiceFlow v1.0

| Удирдамжийн шаардлага | Файл/хэрэгжилт | Шалгалт |
|---|---|---|
| Тодорхой асуудал, шинэлэг шийдэл | Word тайлан 1–3-р бүлэг | Бэлтгэсэн |
| Олон улсын / дотоодын жишээ | Word тайлан 2-р бүлэг | Урьдчилсан судалгаа |
| UI/UX Figma | Figma Make болон Flutter Material 3 UI | Figma interactive prototype |
| Дизайны дагуу код | lib/screens, core/theme.dart | Static review; device test шаардлагатай |
| Өгөгдлийн сантай холбох | SQLite sqflite LocalDatabase, optional Firebase | SQLite source implemented; device test шаардлагатай |
| User requirements | Word тайлан 4-р бүлэг | Бэлтгэсэн |
| Functional requirements | Word тайлан 5-р бүлэг | Бэлтгэсэн |
| Non-functional requirements | Word тайлан 6-р бүлэг | Бэлтгэсэн; хэмжилт хийгээгүй |
| Үр дүнгийн зураг, кодын тайлбар | Word тайлан 7-р бүлэг, архитектур diagram | Бодит Android screenshot дутуу |
| Дүгнэлт, материал, хавсралт | Word тайлан 8–10-р бүлэг | Бэлтгэсэн |
| A3 постер | VoiceFlow_AI_A3_Poster.pdf | A3 layout verified |
| 20 онооны хүснэгт | Удирдамжид задраагүй | Онооны баталгаа өгөх боломжгүй |

## Заавал гүйцээх бодит баталгаажуулалт

- `flutter pub get && flutter analyze && flutter test && flutter run -d DEVICE_ID`
- Android Studio Database Inspector: `SELECT * FROM documents`
- Device screenshot: Home, Editor, Player, Library, Voice, Database Inspector
- Firebase бүртгэл/Firestore тохируулсан бол cloud demo хийх
- Тест хүснэгтийн PASS/FAIL тэмдэглэж Word тайлангийн үр дүнгийн хэсэгт оруулах
