import 'dart:io';
import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';
import '../models/slide_item.dart';

class VideoExporter {
  static Future<String?> exportSlidesToVideo({
    required List<SlideItem> slides,
    String? audioPath,
    required Function(double progressRatio) onProgress,
  }) async {
    if (slides.isEmpty) return null;

    final tempDir = await getTemporaryDirectory();
    final concatFile = File('${tempDir.path}/slides_list.txt');
    final outputPath = '${tempDir.path}/final_video_${DateTime.now().millisecondsSinceEpoch}.mp4';

    double totalDuration = 0;
    final StringBuffer buffer = StringBuffer();

    for (final slide in slides) {
      buffer.writeln("file '${slide.imagePath}'");
      buffer.writeln("duration ${slide.durationSeconds}");
      totalDuration += slide.durationSeconds;
    }
    buffer.writeln("file '${slides.last.imagePath}'");
    await concatFile.writeAsString(buffer.toString());

    final String hwCodec = Platform.isIOS ? 'h264_videotoolbox' : 'h264_mediacodec';
    bool success = await _runFfmpegCommand(
      concatPath: concatFile.path,
      audioPath: audioPath,
      outputPath: outputPath,
      videoCodec: hwCodec,
      totalDurationMs: (totalDuration * 1000).toInt(),
      onProgress: onProgress,
    );

    if (!success) {
      success = await _runFfmpegCommand(
        concatPath: concatFile.path,
        audioPath: audioPath,
        outputPath: outputPath,
        videoCodec: 'libx264 -preset ultrafast',
        totalDurationMs: (totalDuration * 1000).toInt(),
        onProgress: onProgress,
      );
    }

    return success ? outputPath : null;
  }

  static Future<bool> _runFfmpegCommand({
    required String concatPath,
    String? audioPath,
    required String outputPath,
    required String videoCodec,
    required int totalDurationMs,
    required Function(double progressRatio) onProgress,
  }) async {
    final String audioInput = (audioPath != null && audioPath.isNotEmpty)
        ? '-i "$audioPath" -c:a aac -b:a 128k -shortest'
        : '-an';

    final String command =
        '-y -f concat -safe 0 -i "$concatPath" $audioInput '
        '-c:v $videoCodec -b:v 4M -r 30 -pix_fmt yuv420p "$outputPath"';

    final session = await FFmpegKit.executeAsync(
      command,
      null,
      null,
      (statistics) {
        final timeInMs = statistics.getTime();
        if (timeInMs > 0 && totalDurationMs > 0) {
          final ratio = (timeInMs / totalDurationMs).clamp(0.0, 1.0);
          onProgress(ratio);
        }
      },
    );

    final returnCode = await session.getReturnCode();
    return ReturnCode.isSuccess(returnCode);
  }
}
