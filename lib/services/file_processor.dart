import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import '../models/slide_item.dart';

class FileProcessor {
  static const int targetWidth = 1080;
  static const int targetHeight = 1920;

  static Future<Directory> getProjectTempDir() async {
    final tempDir = await getTemporaryDirectory();
    final projectDir = Directory('${tempDir.path}/video_project_slides');
    if (!await projectDir.exists()) {
      await projectDir.create(recursive: true);
    }
    return projectDir;
  }

  static Future<void> clearTempSlides() async {
    final dir = await getProjectTempDir();
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
  }

  static Future<List<SlideItem>> processImages(List<String> sourcePaths, int startIndex) async {
    final projectDir = await getProjectTempDir();
    List<SlideItem> slides = [];

    for (int i = 0; i < sourcePaths.length; i++) {
      final index = startIndex + i;
      final outPath = '${projectDir.path}/slide_${index.toString().padLeft(3, '0')}.jpg';

      await compute(_resizeAndPadImage, {
        'src': sourcePaths[i],
        'dst': outPath,
        'w': targetWidth,
        'h': targetHeight,
      });

      slides.add(SlideItem(
        id: 'img_$index_${DateTime.now().millisecondsSinceEpoch}',
        imagePath: outPath,
      ));
    }
    return slides;
  }

  static Future<List<SlideItem>> processPdf(String pdfPath, int startIndex) async {
    final projectDir = await getProjectTempDir();
    final document = await PdfDocument.openFile(pdfPath);
    List<SlideItem> slides = [];

    for (int pageNum = 1; pageNum <= document.pagesCount; pageNum++) {
      final page = await document.getPage(pageNum);
      final pageImage = await page.render(
        width: targetWidth.toDouble(),
        height: (targetWidth * (page.height / page.width)),
        format: PdfPageImageFormat.jpeg,
        backgroundColor: '#FFFFFF',
      );
      await page.close();

      if (pageImage != null) {
        final index = startIndex + (pageNum - 1);
        final rawTempPath = '${projectDir.path}/raw_pdf_$index.jpg';
        final outPath = '${projectDir.path}/slide_${index.toString().padLeft(3, '0')}.jpg';

        await File(rawTempPath).writeAsBytes(pageImage.bytes);

        await compute(_resizeAndPadImage, {
          'src': rawTempPath,
          'dst': outPath,
          'w': targetWidth,
          'h': targetHeight,
        });

        await File(rawTempPath).delete();

        slides.add(SlideItem(
          id: 'pdf_$index_${DateTime.now().millisecondsSinceEpoch}',
          imagePath: outPath,
        ));
      }
    }
    await document.close();
    return slides;
  }

  static void _resizeAndPadImage(Map<String, dynamic> params) {
    final Uint8List bytes = File(params['src']).readAsBytesSync();
    final img.Image? original = img.decodeImage(bytes);
    if (original == null) return;

    final int w = params['w'];
    final int h = params['h'];

    final img.Image canvas = img.Image(width: w, height: h);
    img.fill(canvas, color: img.ColorRgb8(15, 15, 20));

    final double ratio = (w / original.width < h / original.height)
        ? w / original.width
        : h / original.height;

    final int newW = (original.width * ratio).round();
    final int newH = (original.height * ratio).round();
    final img.Image resized = img.copyResize(original, width: newW, height: newH);

    final int offsetX = ((w - newW) / 2).round();
    final int offsetY = ((h - newH) / 2).round();
    img.compositeImage(canvas, resized, dstX: offsetX, dstY: offsetY);

    File(params['dst']).writeAsBytesSync(img.encodeJpg(canvas, quality: 88));
  }
}
