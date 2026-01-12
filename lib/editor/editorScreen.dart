import 'dart:io';
import 'package:ffmpeg_kit_flutter_new_full/ffmpeg_kit.dart';
import 'package:ffmpeg_kit_flutter_new_full/return_code.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_editor/video_editor.dart';
import 'package:video_player/video_player.dart';
import 'package:path/path.dart' as path;

class Editorscreen extends StatefulWidget {
  const Editorscreen({super.key});

  @override
  State<Editorscreen> createState() => _EditorscreenState();
}

class _EditorscreenState extends State<Editorscreen> {
  final ImagePicker _picker = ImagePicker();
  VideoEditorController? _videoEditorController;
  VideoPlayerController? _videoPlayerController;
  bool canShowEditor = false;
  List<Map<String, String>> trimmedVideos = [];
  bool isSeeking = false;

  Future<void> _pickVideo() async {
    final XFile? file = await _picker.pickVideo(source: ImageSource.gallery);
    if (file != null) {
      _videoEditorController = VideoEditorController.file(
        File(file.path),
        minDuration: const Duration(seconds: 1),
        maxDuration: const Duration(seconds: 53),
      );
      _videoPlayerController = VideoPlayerController.file(File(file.path));

      try {
        await Future.wait([
          _videoEditorController!.initialize(),
          _videoPlayerController!.initialize(),
        ]);

        _videoPlayerController!.addListener(() {
          if (_videoPlayerController!.value.position >=
              _videoEditorController!.endTrim) {
            _videoPlayerController!.pause();
          }
        });

        setState(() {
          canShowEditor = true;
        });
      } catch (e) {
        print("Initialization error: $e");
      }
    }
  }

  Future<void> _trimVideo() async {
    if (_videoEditorController == null) return;

    final int start = _videoEditorController!.startTrim.inSeconds;
    final int duration = (_videoEditorController!.endTrim -
        _videoEditorController!.startTrim)
        .inSeconds;

    final Directory tempDir = await getTemporaryDirectory();
    final String outputPath = path.join(
      tempDir.path,
      "trimmed_${DateTime.now().millisecondsSinceEpoch}.mp4",
    );

    final String command =
        "-y -ss $start -i '${_videoEditorController!.file.path}' -t $duration -c copy '$outputPath'";

    print("📌 FFmpeg command:\n$command");

    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();
    final logs = await session.getAllLogsAsString();

    print("📌 FFmpeg logs:\n$logs");
    print("📌 ReturnCode: $returnCode");

    if (ReturnCode.isSuccess(returnCode)) {
      print("✅ Trim successful");
      _generateThumbnail(
        outputPath,
        DateTime.now().millisecondsSinceEpoch.toString(),
      );
    } else {
      print("❌ Trim failed");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to export video")),
      );
    }
  }

  Future<void> _generateThumbnail(
      String videoPath, String timestamp) async {
    final Directory tempDir = await getTemporaryDirectory();
    final String outputThumbPath =
    path.join(tempDir.path, "thumb_$timestamp.jpg");

    final String command =
        "-y -i '$videoPath' -ss 0 -vframes 1 '$outputThumbPath'";

    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();

    if (ReturnCode.isSuccess(returnCode) &&
        await File(outputThumbPath).exists()) {
      setState(() {
        trimmedVideos.add({
          "video": videoPath,
          "thumbnail": outputThumbPath,
        });
      });
    } else {
      print("❌ Thumbnail generation failed or file missing.");
    }
  }

  Future<void> _mergeVideos() async {
    if (trimmedVideos.isEmpty) return;

    final Directory tempDir = await getTemporaryDirectory();
    final String mergedVideoPath = "${tempDir.path}/merged_video.mp4";
    final String fileListPath = "${tempDir.path}/file_list.txt";

    final fileList = File(fileListPath);
    final String fileListContent = trimmedVideos
        .map((e) => "file '${e['video']}'")
        .join("\n");
    await fileList.writeAsString(fileListContent);

    final String command =
        "-y -f concat -safe 0 -i '$fileListPath' -c copy '$mergedVideoPath'";

    final session = await FFmpegKit.execute(command);
    final returnCode = await session.getReturnCode();
    final mergeOutput = await session.getOutput();

    if (ReturnCode.isSuccess(returnCode)) {
      print("Merge video saved to $mergedVideoPath");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text("Final video exported to:\n$mergedVideoPath")),
      );
    } else {
      print("❌ Merge failed: $mergeOutput");
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to merge videos")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Video Editor",
            style: TextStyle(color: Colors.white)),
        leading: IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(CupertinoIcons.back, color: Colors.white),
        ),
        backgroundColor: Colors.black,
      ),
      body: Container(
        width: double.infinity,
        color: Colors.black,
        child: Column(
          children: [
            if (canShowEditor &&
                _videoPlayerController!.value.isInitialized &&
                _videoEditorController!.initialized) ...[
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    Expanded(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          AspectRatio(
                            aspectRatio:
                            _videoPlayerController!.value.aspectRatio,
                            child:
                            VideoPlayer(_videoPlayerController!),
                          ),
                          IconButton(
                            onPressed: () {
                              setState(() {
                                if (_videoPlayerController!
                                    .value.isPlaying) {
                                  _videoPlayerController!.pause();
                                } else {
                                  if (!isSeeking) {
                                    _videoPlayerController!.seekTo(
                                        _videoEditorController!.startTrim);
                                  }
                                  _videoPlayerController!.play();
                                }
                              });
                            },
                            icon: Icon(
                              _videoPlayerController!.value.isPlaying
                                  ? Icons.pause
                                  : Icons.play_arrow,
                              color: Colors.white,
                              size: 48,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Slider(
                      value: _videoPlayerController!
                          .value
                          .position
                          .inMilliseconds
                          .toDouble(),
                      max: _videoPlayerController!
                          .value
                          .duration
                          .inMilliseconds
                          .toDouble(),
                      onChangeStart: (value) => isSeeking = true,
                      onChanged: (value) {
                        _videoPlayerController!.seekTo(
                          Duration(milliseconds: value.toInt()),
                        );
                        setState(() {});
                      },
                      onChangeEnd: (value) {
                        isSeeking = false;
                        _videoPlayerController!.play();
                      },
                    ),
                  ],
                ),
              ),

              Expanded(
                flex: 2,
                child: ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: trimmedVideos.length,
                  onReorder: (oldIndex, newIndex) {
                    if (newIndex > oldIndex) newIndex--;
                    final item = trimmedVideos.removeAt(oldIndex);
                    trimmedVideos.insert(newIndex, item);
                  },
                  itemBuilder: (context, index) {
                    final thumb = trimmedVideos[index]["thumbnail"];
                    final video = trimmedVideos[index]["video"];
                    return ReorderableDragStartListener(
                      index: index,
                      key: ValueKey(video),
                      child: Container(
                        width: 100,
                        margin: const EdgeInsets.all(8),
                        child: Stack(
                          children: [
                            (thumb != null &&
                                File(thumb).existsSync())
                                ? Image.file(
                              File(thumb),
                              fit: BoxFit.cover,
                              width: double.infinity,
                            )
                                : const Center(
                                child: Icon(Icons.broken_image,
                                    color: Colors.grey)),
                            Positioned(
                              right: 0,
                              top: 0,
                              child: IconButton(
                                icon:
                                const Icon(Icons.delete, color: Colors.red),
                                onPressed: () {
                                  setState(() {
                                    trimmedVideos.removeAt(index);
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              TrimSlider(
                controller: _videoEditorController!,
                height: 60,
                horizontalMargin: 16,
                child: TrimTimeline(
                    controller: _videoEditorController!),
              ),

              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment:
                  MainAxisAlignment.spaceAround,
                  children: [
                    IconButton(
                      onPressed: _trimVideo,
                      icon: const Icon(Icons.content_cut,
                          color: Colors.white),
                    ),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.crop,
                          color: Colors.white),
                    ),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.speed,
                          color: Colors.white),
                    ),
                    IconButton(
                      onPressed: () {},
                      icon: const Icon(Icons.music_note,
                          color: Colors.white),
                    ),
                  ],
                ),
              ),

              Padding(
                padding: const EdgeInsets.all(16),
                child: ElevatedButton(
                  onPressed: _mergeVideos,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 15),
                  ),
                  child: const Text(
                    "Merge & Export Final Video",
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                ),
              ),
            ] else ...[
              Expanded(
                child: Center(
                  child: Text(
                    "Select a video to start editing",
                    style:
                    TextStyle(fontSize: 16, color: Colors.grey[400]),
                  ),
                ),
              ),
              Padding(
                padding:
                const EdgeInsets.only(bottom: 25),
                child: ElevatedButton(
                  onPressed: _pickVideo,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 30, vertical: 15),
                  ),
                  child: const Text(
                    "Import video",
                    style: TextStyle(
                        fontSize: 16, color: Colors.black),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
