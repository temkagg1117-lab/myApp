import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

class ImportedText {
  const ImportedText({required this.name, required this.text, required this.source,
    this.warning});
  final String name;
  final String text;
  final String source;
  final String? warning;
}

class ImportService {
  /// Locally extracts selectable text from PDF and decodes TXT; does not upload.
  Future<ImportedText?> pickDocument() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom, allowedExtensions: ['txt', 'pdf'], withData: true);
    if (result == null || result.files.isEmpty) return null;
    final file = result.files.single;
    if (file.size > 12 * 1024 * 1024) {
      throw const FormatException('12 MB-аас бага хэмжээтэй файл сонгоно уу.');
    }
    final bytes = file.bytes ?? (file.path != null ? await File(file.path!).readAsBytes() : null);
    if (bytes == null) throw const FormatException('Файлын өгөгдлийг уншиж чадсангүй.');
    final ext = file.extension?.toLowerCase();
    if (ext == 'txt') {
      String text;
      try { text = utf8.decode(bytes); } on FormatException { text = latin1.decode(bytes); }
      if (text.trim().isEmpty) throw const FormatException('Текст файл хоосон байна.');
      return ImportedText(name: file.name, text: text, source: 'txt');
    }
    if (ext == 'pdf') {
      PdfDocument? document;
      try {
        document = PdfDocument(inputBytes: bytes);
        final text = PdfTextExtractor(document).extractText().trim();
        if (text.isEmpty) {
          throw const FormatException('Энэ PDF нь скан зураг байна. Зургийн OCR горимоор туршина уу.');
        }
        return ImportedText(name: file.name, text: text, source: 'pdf');
      } finally { document?.dispose(); }
    }
    throw const FormatException('Зөвхөн PDF болон TXT файл дэмжинэ.');
  }

  /// ML Kit Latin recognizer is reliable for Latin text, but NOT guaranteed for
  /// Mongolian Cyrillic. Users must review and edit extracted text.
  Future<ImportedText?> scanImage({required bool camera}) async {
    final image = await ImagePicker().pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 95, maxWidth: 2200);
    if (image == null) return null;
    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final result = await recognizer.processImage(InputImage.fromFilePath(image.path));
      if (result.text.trim().isEmpty) {
        throw const FormatException('Зургийн текст танигдсангүй. Илүү тод зураг ашиглана уу.');
      }
      return ImportedText(
        name: 'Зураг — ${DateTime.now().year}.${DateTime.now().month}.${DateTime.now().day}',
        text: result.text, source: 'image',
        warning: 'OCR нь Монгол кирилл текстийг найдвартай таних баталгаагүй. Үр дүнг засаад хадгална уу.');
    } finally { await recognizer.close(); }
  }
}
