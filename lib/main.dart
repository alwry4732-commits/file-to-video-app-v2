import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'models/slide_item.dart';
import 'services/file_processor.dart';
import 'services/video_exporter.dart';

void main() {
  runApp(const MaterialApp(
    debugShowCheckedModeBanner: false,
    home: Directionality(
      textDirection: TextDirection.rtl,
      child: VideoCreatorScreen(),
    ),
  ));
}

class VideoCreatorScreen extends StatefulWidget {
  const VideoCreatorScreen({super.key});

  @override
  State<VideoCreatorScreen> createState() => _VideoCreatorScreenState();
}

class _VideoCreatorScreenState extends State<VideoCreatorScreen> {
  List<SlideItem> slides = [];
  String? audioPath;
  String? audioName;
  bool isProcessingFiles = false;
  bool isExporting = false;
  double exportProgress = 0.0;

  @override
  void initState() {
    super.initState();
    FileProcessor.clearTempSlides();
  }

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      allowMultiple: true,
    );
    if (result == null) return;

    setState(() => isProcessingFiles = true);
    final paths = result.paths.whereType<String>().toList();
    final newSlides = await FileProcessor.processImages(paths, slides.length);
    setState(() {
      slides.addAll(newSlides);
      isProcessingFiles = false;
    });
  }

  Future<void> _pickPdf() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result == null || result.files.single.path == null) return;

    setState(() => isProcessingFiles = true);
    final newSlides = await FileProcessor.processPdf(result.files.single.path!, slides.length);
    setState(() {
      slides.addAll(newSlides);
      isProcessingFiles = false;
    });
  }

  Future<void> _pickAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio);
    if (result == null || result.files.single.path == null) return;

    setState(() {
      audioPath = result.files.single.path;
      audioName = result.files.single.name;
    });
  }

  Future<void> _exportVideo() async {
    if (slides.isEmpty) return;

    setState(() {
      isExporting = true;
      exportProgress = 0.0;
    });

    final outputPath = await VideoExporter.exportSlidesToVideo(
      slides: slides,
      audioPath: audioPath,
      onProgress: (ratio) {
        setState(() => exportProgress = ratio);
      },
    );

    if (outputPath != null) {
      await Gal.putVideo(outputPath);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم حفظ الفيديو بنجاح في معرض الصور!')),
        );
      }
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('حدث خطأ أثناء إنشاء الفيديو.')),
      );
    }

    setState(() => isExporting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('صانع الفيديو من الملفات'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isProcessingFiles || isExporting ? null : _pickImages,
                    icon: const Icon(Icons.image),
                    label: const Text('إضافة صور'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isProcessingFiles || isExporting ? null : _pickPdf,
                    icon: const Icon(Icons.picture_as_pdf),
                    label: const Text('ملف PDF'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: isProcessingFiles || isExporting ? null : _pickAudio,
                    icon: const Icon(Icons.audiotrack),
                    label: const Text('صوت'),
                  ),
                ),
              ],
            ),
          ),
          if (audioName != null)
            ListTile(
              leading: const Icon(Icons.music_note, color: Colors.indigo),
              title: Text('الملف الصوتي: $audioName', maxLines: 1, overflow: TextOverflow.ellipsis),
              trailing: IconButton(
                icon: const Icon(Icons.close, color: Colors.red),
                onPressed: () => setState(() {
                  audioPath = null;
                  audioName = null;
                }),
              ),
            ),
          if (isProcessingFiles)
            const Padding(
              padding: EdgeInsets.all(16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(width: 12),
                  Text('جاري تجهيز الملفات وتحسين الدقة...'),
                ],
              ),
            ),
          Expanded(
            child: slides.isEmpty
                ? const Center(child: Text('أضف صوراً أو ملف PDF للبدء'))
                : ReorderableListView.builder(
                    itemCount: slides.length,
                    onReorder: (oldIndex, newIndex) {
                      setState(() {
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = slides.removeAt(oldIndex);
                        slides.insert(newIndex, item);
                      });
                    },
                    itemBuilder: (context, index) {
                      final slide = slides[index];
                      return Card(
                        key: ValueKey(slide.id),
                        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        child: ListTile(
                          leading: Image.file(
                            File(slide.imagePath),
                            width: 45,
                            height: 75,
                            fit: BoxFit.cover,
                          ),
                          title: Text('شريحة ${index + 1}'),
                          subtitle: Row(
                            children: [
                              const Text('المدة: '),
                              DropdownButton<double>(
                                value: slide.durationSeconds,
                                items: [2.0, 3.0, 5.0, 8.0, 10.0]
                                    .map((sec) => DropdownMenuItem(
                                          value: sec,
                                          child: Text('${sec.toInt()} ثوانٍ'),
                                        ))
                                    .toList(),
                                onChanged: (val) {
                                  if (val != null) {
                                    setState(() => slide.durationSeconds = val);
                                  }
                                },
                              ),
                            ],
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete_outline, color: Colors.red),
                            onPressed: () => setState(() => slides.removeAt(index)),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          if (isExporting)
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                children: [
                  LinearProgressIndicator(value: exportProgress),
                  const SizedBox(height: 8),
                  Text('جاري إنتاج الفيديو: ${(exportProgress * 100).toInt()}%'),
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green.shade700,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: slides.isEmpty ? null : _exportVideo,
                  icon: const Icon(Icons.movie_creation),
                  label: const Text('تصدير الفيديو وحفظه', style: TextStyle(fontSize: 16)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
