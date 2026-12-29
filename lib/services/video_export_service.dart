import 'dart:io';

import 'package:ffmpeg_kit_flutter_new/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new/return_code.dart';
import 'package:path_provider/path_provider.dart';

/// Encodes PNG frames captured from the editor into an MP4 file.
/// Frames are written one at a time by the caller to keep RAM usage low.
class VideoExportService {
  Future<Directory> createFrameDirectory() async {
    final root = await getTemporaryDirectory();
    final directory = Directory('${root.path}/mafix_export_${DateTime.now().millisecondsSinceEpoch}');
    await directory.create(recursive: true);
    return directory;
  }

  Future<File> encodeMp4({
    required Directory framesDirectory,
    required int frameCount,
    required int width,
    required int height,
    required int fps,
    String? audioPath,
  }) async {
    if (frameCount < 1) throw ArgumentError.value(frameCount, 'frameCount');
    if (width < 2 || height < 2 || fps < 1) throw ArgumentError('Invalid export dimensions or frame rate.');

    final documents = await getApplicationDocumentsDirectory();
    final outputDirectory = Directory('${documents.path}/MAFIX_Exports');
    await outputDirectory.create(recursive: true);
    final output = File('${outputDirectory.path}/MAFIX_${DateTime.now().millisecondsSinceEpoch}.mp4');
    final duration = frameCount / fps;
    final args = <String>[
      '-y',
      '-framerate', '$fps',
      '-i', "'${framesDirectory.path}/frame_%06d.png'",
    ];
    if (audioPath != null && await File(audioPath).exists()) {
      args.addAll(['-i', "'${audioPath.replaceAll("'", "'\\''")}'"]);
    }
    args.addAll([
      '-t', duration.toStringAsFixed(3),
      '-vf', "scale=$width:$height:flags=lanczos,format=yuv420p",
      '-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '23',
      '-r', '$fps',
    ]);
    if (audioPath != null && await File(audioPath).exists()) {
      args.addAll(['-c:a', 'aac', '-b:a', '128k', '-shortest']);
    } else {
      args.add('-an');
    }
    args.addAll(['-movflags', '+faststart', "'${output.path}'"]);

    final session = await FFmpegKit.execute(args.join(' '));
    final code = await session.getReturnCode();
    if (!ReturnCode.isSuccess(code)) {
      final logs = await session.getAllLogsAsString();
      throw StateError('MP4 encoding failed: ${logs ?? 'Unknown FFmpeg error'}');
    }
    if (!await output.exists() || await output.length() == 0) {
      throw StateError('MP4 encoder completed without creating a valid output file.');
    }
    return output;
  }

  Future<void> deleteFrames(Directory directory) async {
    if (await directory.exists()) await directory.delete(recursive: true);
  }
}
