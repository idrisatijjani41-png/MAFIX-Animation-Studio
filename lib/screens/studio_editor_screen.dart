import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:flutter/animation.dart';
import 'package:file_picker/file_picker.dart';
import 'package:just_audio/just_audio.dart';

import '../services/video_export_service.dart';

import '../models/studio_project.dart';
import '../services/project_store.dart';
import '../widgets/asset_artwork.dart';
import '../widgets/character_rig_artwork.dart';

class _AssetDef {
  const _AssetDef(this.name, this.kind, this.source, this.icon);
  final String name;
  final String kind;
  final String source;
  final IconData icon;
}

const _characters = [
  _AssetDef('Man', 'character', 'char_man', Icons.person),
  _AssetDef('Woman', 'character', 'char_woman', Icons.face_3),
];
const _backgrounds = [
  _AssetDef('Sunny park', 'background', 'bg_park', Icons.park),
  _AssetDef('Night scene', 'background', 'bg_night', Icons.nightlight_round),
];
const _props = [
  _AssetDef('Wooden table', 'prop', 'prop_table', Icons.table_restaurant),
];

class StudioEditorScreen extends StatefulWidget {
  const StudioEditorScreen({super.key, required this.project});
  final StudioProject project;
  @override
  State<StudioEditorScreen> createState() => _StudioEditorScreenState();
}

class _StudioEditorScreenState extends State<StudioEditorScreen> with SingleTickerProviderStateMixin {
  final _store = ProjectStore();
  final _picker = ImagePicker();
  String _libraryTab = 'Characters';
  String? _selectedId;
  bool _saving = false;
  bool _showLibrary = true;
  bool _previewing = false;
  double _playheadMs = 0;
  static const double _timelineDurationMs = 10000;
  late final AnimationController _previewController;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final GlobalKey _stageCaptureKey = GlobalKey();
  final VideoExportService _videoExporter = VideoExportService();
  bool _exporting = false;
  double _exportProgress = 0;
  String? _activeAudioId;
  bool _audioPlaying = false;
  int _audioPositionMs = 0;
  int _audioDurationMs = 0;

  static const _motions = ['Idle', 'Walk', 'Run', 'Sit', 'Stand', 'Talk', 'Laugh', 'Cry'];
  static const _expressions = ['Neutral', 'Happy', 'Sad', 'Angry', 'Surprised'];

  @override
  void initState() {
    super.initState();
    _previewController = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));
    _audioPlayer.positionStream.listen((position) {
      if (!mounted) return;
      setState(() => _audioPositionMs = position.inMilliseconds);
    });
    _audioPlayer.durationStream.listen((duration) {
      if (!mounted || duration == null) return;
      setState(() => _audioDurationMs = duration.inMilliseconds);
    });
    _audioPlayer.playerStateStream.listen((state) {
      if (!mounted) return;
      setState(() => _audioPlaying = state.playing);
    });
  }

  @override
  void dispose() {
    _previewController.dispose();
    _audioPlayer.dispose();
    super.dispose();
  }

  void _togglePreview() {
    setState(() => _previewing = !_previewing);
    if (_previewing) {
      _previewController.repeat();
    } else {
      _previewController.stop();
      _previewController.value = 0;
    }
  }

  Future<void> _setCharacterMotion(String? value) async {
    final item = _selected;
    if (item == null || value == null) return;
    setState(() => item.motion = value);
    await _store.save(widget.project);
  }

  Future<void> _setCharacterExpression(String? value) async {
    final item = _selected;
    if (item == null || value == null) return;
    setState(() => item.expression = value);
    await _store.save(widget.project);
  }

  StudioItem? get _selected {
    for (final item in widget.project.items) {
      if (item.id == _selectedId) return item;
    }
    return null;
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await _store.save(widget.project);
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Project saved on this device')));
  }

  Future<void> _addBuiltin(_AssetDef asset) async {
    final item = StudioItem(id: DateTime.now().microsecondsSinceEpoch.toString(), name: asset.name, kind: asset.kind, source: asset.source,
      x: asset.kind == 'background' ? .5 : .5, y: asset.kind == 'background' ? .5 : .65,
      scale: asset.kind == 'background' ? 1 : .75);
    setState(() {
      if (asset.kind == 'background') {
        widget.project.items.removeWhere((element) => element.kind == 'background');
        widget.project.items.insert(0, item);
      } else {
        widget.project.items.add(item);
      }
      _selectedId = item.id;
    });
    await _store.save(widget.project);
  }

  Future<void> _importImage() async {
    final picked = await _picker.pickImage(source: ImageSource.gallery, imageQuality: 95);
    if (picked == null) return;
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/mafix_assets');
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = picked.path.contains('.') ? picked.path.split('.').last : 'png';
    final target = File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.$ext');
    await File(picked.path).copy(target.path);
    final kind = _libraryTab == 'Backgrounds' ? 'background' : 'character';
    final item = StudioItem(id: DateTime.now().microsecondsSinceEpoch.toString(), name: picked.name, kind: kind, source: 'file:${target.path}', scale: kind == 'background' ? 1 : .7, y: kind == 'background' ? .5 : .65);
    setState(() {
      if (kind == 'background') {
        widget.project.items.removeWhere((element) => element.kind == 'background');
        widget.project.items.insert(0, item);
      } else {
        widget.project.items.add(item);
      }
      _selectedId = item.id;
    });
    await _store.save(widget.project);
  }

  void _removeSelected() {
    if (_selectedId == null) return;
    setState(() {
      widget.project.items.removeWhere((item) => item.id == _selectedId);
      _selectedId = null;
    });
    _store.save(widget.project);
  }

  void _addKeyframe() {
    final item = _selected;
    if (item == null) { _message('Select a character or object first.'); return; }
    final frame = StudioKeyframe(timeMs: _playheadMs.round(), x: item.x, y: item.y, scale: item.scale, rotation: item.rotation, motion: item.motion, expression: item.expression);
    item.keyframes.removeWhere((f) => f.timeMs == frame.timeMs);
    item.keyframes.add(frame);
    item.keyframes.sort((a, b) => a.timeMs.compareTo(b.timeMs));
    _store.save(widget.project);
    setState(() {});
    _message('Keyframe added at ${(_playheadMs / 1000).toStringAsFixed(2)}s');
  }

  void _seekTimeline(double value) {
    setState(() => _playheadMs = value);
    for (final item in widget.project.items) {
      final pose = _poseAt(item, value.round());
      if (pose != null) {
        item.x = pose.x; item.y = pose.y; item.scale = pose.scale; item.rotation = pose.rotation;
        item.motion = pose.motion; item.expression = pose.expression;
      }
    }
  }

  StudioKeyframe? _poseAt(StudioItem item, int time) {
    if (item.keyframes.isEmpty) return null;
    final frames = [...item.keyframes]..sort((a,b) => a.timeMs.compareTo(b.timeMs));
    if (time <= frames.first.timeMs) return frames.first;
    if (time >= frames.last.timeMs) return frames.last;
    var rightIndex = frames.indexWhere((f) => f.timeMs >= time);
    if (rightIndex <= 0) return frames.first;
    final a = frames[rightIndex - 1], b = frames[rightIndex];
    final t = (time - a.timeMs) / (b.timeMs - a.timeMs);
    return StudioKeyframe(timeMs: time, x: _lerp(a.x,b.x,t), y: _lerp(a.y,b.y,t), scale: _lerp(a.scale,b.scale,t), rotation: _lerp(a.rotation,b.rotation,t), motion: t < .5 ? a.motion : b.motion, expression: t < .5 ? a.expression : b.expression);
  }
  double _lerp(double a, double b, double t) => a + (b-a)*t;

  void _changeScale(double value) {
    final item = _selected;
    if (item == null) return;
    setState(() => item.scale = value);
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () async { await _save(); if (mounted) Navigator.pop(context); }),
        title: Text(widget.project.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        actions: [IconButton(tooltip: 'Export MP4', onPressed: _exporting ? null : _showExportOptions, icon: const Icon(Icons.movie_creation_outlined)), IconButton(tooltip: 'Save', onPressed: _save, icon: _saving ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.save_outlined))],
      ),
      body: Column(children: [
        _topTools(),
        if (_exporting) LinearProgressIndicator(value: _exportProgress),
        Expanded(child: Row(children: [
          if (_showLibrary) SizedBox(width: 116, child: _libraryPanel()),
          Expanded(child: _stageArea()),
        ])),
        _bottomPanel(selected),
        _audioPanel(),
        _timelinePanel(selected),
      ]),
    );
  }

  Widget _topTools() => Container(color: const Color(0xFF1A2029), padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6), child: Row(children: [
    IconButton(visualDensity: VisualDensity.compact, tooltip: 'Toggle library', onPressed: () => setState(() => _showLibrary = !_showLibrary), icon: const Icon(Icons.dashboard_customize_outlined)),
    const SizedBox(width: 4),
    const Text('SCENE 1', style: TextStyle(fontSize: 11, letterSpacing: 1, color: Colors.white70)),
    const Spacer(),
    IconButton(visualDensity: VisualDensity.compact, tooltip: _previewing ? 'Stop animation preview' : 'Play animation preview', onPressed: _togglePreview, icon: Icon(_previewing ? Icons.stop_circle_outlined : Icons.play_circle_outline)),
    IconButton(visualDensity: VisualDensity.compact, tooltip: 'Add image', onPressed: _importImage, icon: const Icon(Icons.add_photo_alternate_outlined)),
  ]));

  Widget _libraryPanel() {
    final assets = switch (_libraryTab) { 'Backgrounds' => _backgrounds, 'Props' => _props, _ => _characters };
    return Container(color: const Color(0xFF171C24), child: Column(children: [
      Padding(padding: const EdgeInsets.all(6), child: Column(children: [
        _tabButton('Characters', Icons.people_alt_outlined),
        _tabButton('Backgrounds', Icons.landscape_outlined),
        _tabButton('Props', Icons.chair_outlined),
      ])),
      const Divider(height: 1),
      Expanded(child: ListView(padding: const EdgeInsets.all(6), children: [
        ...assets.map((asset) => InkWell(onTap: () => _addBuiltin(asset), borderRadius: BorderRadius.circular(9), child: Container(margin: const EdgeInsets.only(bottom: 8), decoration: BoxDecoration(color: const Color(0xFF252D38), borderRadius: BorderRadius.circular(9)), child: Column(children: [
          SizedBox(height: 72, width: double.infinity, child: ClipRRect(borderRadius: const BorderRadius.vertical(top: Radius.circular(9)), child: AssetArtwork(source: asset.source))),
          Padding(padding: const EdgeInsets.all(5), child: Text(asset.name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10))),
        ])))),
        OutlinedButton.icon(onPressed: _importImage, icon: const Icon(Icons.upload_file, size: 15), label: const Text('Import', style: TextStyle(fontSize: 11)), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8))),
      ])),
    ]));
  }

  Widget _tabButton(String title, IconData icon) => Padding(padding: const EdgeInsets.only(bottom: 4), child: InkWell(onTap: () => setState(() => _libraryTab = title), borderRadius: BorderRadius.circular(7), child: Container(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4), decoration: BoxDecoration(color: _libraryTab == title ? const Color(0xFF145F59) : Colors.transparent, borderRadius: BorderRadius.circular(7)), child: Column(children: [Icon(icon, size: 19), const SizedBox(height: 3), Text(title, style: const TextStyle(fontSize: 9), textAlign: TextAlign.center)]))));

  Widget _stageArea() => Container(color: const Color(0xFF0D1015), padding: const EdgeInsets.all(10), child: Center(child: AspectRatio(aspectRatio: 9 / 16, child: LayoutBuilder(builder: (context, constraints) {
    final w = constraints.maxWidth;
    final h = constraints.maxHeight;
    return AnimatedBuilder(
      animation: _previewController,
      builder: (context, _) {
        final backgrounds = widget.project.items.where((item) => item.kind == 'background');
        final bg = backgrounds.isEmpty ? null : backgrounds.first;
        final foreground = widget.project.items.where((item) => item.kind != 'background').toList();
        return RepaintBoundary(key: _stageCaptureKey, child: ClipRRect(borderRadius: BorderRadius.circular(5), child: Stack(fit: StackFit.expand, children: [
          if (bg != null) AssetArtwork(source: bg.source) else const _BlankStage(),
          if (bg == null) const Positioned(left: 8, top: 8, child: Text('Add a background', style: TextStyle(color: Colors.white70, fontSize: 10))),
          ...foreground.map((item) {
            final width = item.source.startsWith('file:') ? w * .42 * item.scale : w * .34 * item.scale;
            final height = h * .35 * item.scale;
            final isBuiltinCharacter = item.kind == 'character' && item.source.startsWith('char_');
            final phase = _previewing ? _previewController.value : 0.0;
            final artwork = isBuiltinCharacter
                ? CharacterRigArtwork(source: item.source, motion: _audioPlaying ? 'Talk' : item.motion, expression: item.expression, phase: _audioPlaying ? ((_audioPositionMs % 1200) / 1200.0) : phase)
                : AssetArtwork(source: item.source);
            final pose = _poseAt(item, _playheadMs.round());
            final px = pose?.x ?? item.x; final py = pose?.y ?? item.y; final ps = pose?.scale ?? item.scale; final pr = pose?.rotation ?? item.rotation;
            final displayWidth = item.source.startsWith('file:') ? w * .42 * ps : w * .34 * ps;
            final displayHeight = h * .35 * ps;
            return Positioned(left: px * w - displayWidth / 2, top: py * h - displayHeight / 2, width: displayWidth, height: displayHeight,
              child: GestureDetector(onTap: () => setState(() => _selectedId = item.id), onPanUpdate: (details) => setState(() { item.x = (item.x + details.delta.dx / w).clamp(.02, .98); item.y = (item.y + details.delta.dy / h).clamp(.02, .98); _selectedId = item.id; }), child: Transform.rotate(angle: pr * 3.14159 / 180, child: Container(decoration: _selectedId == item.id ? BoxDecoration(border: Border.all(color: Theme.of(context).colorScheme.primary, width: 1.5)) : null, child: artwork))));
          }),
        ])));
      },
    );
  }))));

  Future<void> _showExportOptions() async {
    var quality = 720;
    final selected = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(builder: (context, setDialogState) => AlertDialog(
        title: const Text('Export MP4'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Portrait 9:16 · 24 FPS · First audio track if available'),
          const SizedBox(height: 12),
          RadioListTile<int>(value: 720, groupValue: quality, onChanged: (v) => setDialogState(() => quality = v!), title: const Text('720p (recommended)')),
          RadioListTile<int>(value: 1080, groupValue: quality, onChanged: (v) => setDialogState(() => quality = v!), title: const Text('1080p (slower, more storage)')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(context, quality), child: const Text('Export'))],
      )),
    );
    if (selected != null) await _exportMp4(selected);
  }

  Future<void> _exportMp4(int quality) async {
    if (_exporting) return;
    final boundary = _stageCaptureKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) {
      _message('Animation canvas is not ready.');
      return;
    }
    setState(() { _exporting = true; _exportProgress = 0; _previewing = true; });
    _previewController.stop();
    final oldPlayhead = _playheadMs;
    Directory? frames;
    try {
      frames = await _videoExporter.createFrameDirectory();
      const fps = 24;
      const durationMs = 10000;
      final frameCount = (durationMs / 1000 * fps).round();
      final pixelRatio = quality / boundary.size.width;
      for (var i = 0; i < frameCount; i++) {
        if (!mounted) return;
        _seekTimeline(i * 1000 / fps);
        _previewController.value = (i / fps % 1.2) / 1.2;
        await WidgetsBinding.instance.endOfFrame;
        final current = _stageCaptureKey.currentContext?.findRenderObject();
        if (current is! RenderRepaintBoundary) throw StateError('Canvas capture surface is unavailable.');
        final image = await current.toImage(pixelRatio: pixelRatio);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        image.dispose();
        if (bytes == null) throw StateError('Could not capture animation frame ${i + 1}.');
        final frame = File('${frames.path}/frame_${(i + 1).toString().padLeft(6, '0')}.png');
        await frame.writeAsBytes(bytes.buffer.asUint8List(), flush: false);
        if (i % 3 == 0 || i == frameCount - 1) {
          if (mounted) setState(() => _exportProgress = ((i + 1) / frameCount) * 0.8);
        }
      }
      if (mounted) setState(() => _exportProgress = 0.9);
      final audio = _activeAudio?.path;
      final output = await _videoExporter.encodeMp4(
        framesDirectory: frames,
        frameCount: frameCount,
        width: quality,
        height: (quality * 16 / 9).round(),
        fps: fps,
        audioPath: audio,
      );
      if (mounted) _message('MP4 saved: ${output.path}');
    } catch (error) {
      if (mounted) _message('Export failed: $error');
    } finally {
      if (frames != null) {
        try { await _videoExporter.deleteFrames(frames); } catch (_) {}
      }
      if (mounted) {
        _seekTimeline(oldPlayhead);
        setState(() { _exporting = false; _exportProgress = 0; _previewing = false; });
      }
    }
  }

  Future<void> _importAudio() async {
    final result = await FilePicker.platform.pickFiles(type: FileType.audio, allowMultiple: false);
    if (result == null || result.files.single.path == null) return;
    final picked = result.files.single;
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/mafix_audio');
    if (!await dir.exists()) await dir.create(recursive: true);
    final ext = picked.extension ?? 'audio';
    final target = File('${dir.path}/${DateTime.now().microsecondsSinceEpoch}.$ext');
    await File(picked.path!).copy(target.path);
    final clip = StudioAudioClip(id: DateTime.now().microsecondsSinceEpoch.toString(), name: picked.name, path: target.path);
    setState(() { widget.project.audioClips.add(clip); _activeAudioId = clip.id; });
    await _loadAudio(clip);
    await _store.save(widget.project);
  }

  Future<void> _loadAudio(StudioAudioClip clip) async {
    try {
      await _audioPlayer.stop();
      await _audioPlayer.setFilePath(clip.path);
      await _audioPlayer.setVolume(clip.volume.clamp(0.0, 1.0));
      if (mounted) setState(() { _activeAudioId = clip.id; _audioDurationMs = _audioPlayer.duration?.inMilliseconds ?? clip.durationMs; _audioPositionMs = 0; });
    } catch (e) { _message('Could not open audio: $e'); }
  }

  StudioAudioClip? get _activeAudio {
    for (final clip in widget.project.audioClips) { if (clip.id == _activeAudioId) return clip; }
    return widget.project.audioClips.isEmpty ? null : widget.project.audioClips.first;
  }

  Future<void> _toggleAudio() async {
    final clip = _activeAudio;
    if (clip == null) { _message('Import an audio file first.'); return; }
    if (_audioPlayer.processingState == ProcessingState.idle || _activeAudioId != clip.id) await _loadAudio(clip);
    if (_audioPlayer.playing) { await _audioPlayer.pause(); } else { await _audioPlayer.play(); }
  }

  Future<void> _removeAudio(StudioAudioClip clip) async {
    if (_activeAudioId == clip.id) { await _audioPlayer.stop(); setState(() { _activeAudioId = null; _audioPlaying = false; }); }
    setState(() => widget.project.audioClips.removeWhere((c) => c.id == clip.id));
    await _store.save(widget.project);
  }

  Widget _audioPanel() => Container(
    color: const Color(0xFF151B23), padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Icon(Icons.graphic_eq, size: 16, color: Colors.tealAccent), const SizedBox(width: 6), const Text('AUDIO STUDIO', style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.bold)), const Spacer(), TextButton.icon(onPressed: _importAudio, icon: const Icon(Icons.audio_file, size: 16), label: const Text('Import audio', style: TextStyle(fontSize: 10)))]),
      if (widget.project.audioClips.isEmpty) const Text('Import MP3, M4A, WAV or another Android-supported audio file.', style: TextStyle(fontSize: 9, color: Colors.white54))
      else ...[
        for (final clip in widget.project.audioClips) Row(children: [
          Expanded(child: InkWell(onTap: () => _loadAudio(clip), child: Text(clip.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, color: _activeAudioId == clip.id ? Colors.tealAccent : Colors.white)))),
          IconButton(visualDensity: VisualDensity.compact, iconSize: 18, onPressed: () => _removeAudio(clip), icon: const Icon(Icons.close, color: Colors.redAccent)),
        ]),
        Row(children: [IconButton(visualDensity: VisualDensity.compact, onPressed: _toggleAudio, icon: Icon(_audioPlaying ? Icons.pause_circle : Icons.play_circle, color: Colors.tealAccent)), Expanded(child: Slider(value: _audioPositionMs.clamp(0, _audioDurationMs > 0 ? _audioDurationMs : 1).toDouble(), min: 0, max: (_audioDurationMs > 0 ? _audioDurationMs : 1).toDouble(), onChanged: (v) => _audioPlayer.seek(Duration(milliseconds: v.round())))), Text('${(_audioPositionMs / 1000).toStringAsFixed(1)}s', style: const TextStyle(fontSize: 9, color: Colors.white60))]),
        const Text('Audio playback is available. Clip start offset and automatic phoneme-level lip sync are planned for later refinement.', style: TextStyle(fontSize: 9, color: Colors.white54)),
      ],
    ]),
  );

  Widget _timelinePanel(StudioItem? selected) => Container(
    color: const Color(0xFF10151C), padding: const EdgeInsets.fromLTRB(12, 7, 12, 9),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [const Text('TIMELINE', style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.bold)), const Spacer(), Text('${(_playheadMs/1000).toStringAsFixed(2)}s / 10.00s', style: const TextStyle(fontSize: 10, color: Colors.white60)), const SizedBox(width: 8), IconButton(visualDensity: VisualDensity.compact, tooltip: 'Add keyframe', onPressed: selected == null ? null : _addKeyframe, icon: const Icon(Icons.add_box_outlined, color: Colors.tealAccent))]),
      Slider(value: _playheadMs.clamp(0, _timelineDurationMs), min: 0, max: _timelineDurationMs, onChanged: _seekTimeline),
      SizedBox(height: 35, child: ListView(scrollDirection: Axis.horizontal, children: [
        for (final item in widget.project.items) Padding(padding: const EdgeInsets.only(right: 6), child: Container(padding: const EdgeInsets.symmetric(horizontal: 8), decoration: BoxDecoration(color: _selectedId == item.id ? const Color(0xFF145F59) : const Color(0xFF252D38), borderRadius: BorderRadius.circular(7)), child: Row(mainAxisSize: MainAxisSize.min, children: [Text(item.name, style: const TextStyle(fontSize: 10)), const SizedBox(width: 6), ...item.keyframes.map((f) => InkWell(onTap: () => _seekTimeline(f.timeMs.toDouble()), child: const Padding(padding: EdgeInsets.symmetric(horizontal: 2), child: Icon(Icons.diamond, size: 13, color: Colors.amber))))]))),
      ])),
      const Text('Move the playhead, change an object pose, then tap + to save a keyframe. Scrub to preview interpolated positions and sizes.', style: TextStyle(fontSize: 9, color: Colors.white54)),
    ]));

  Widget _bottomPanel(StudioItem? selected) => Container(color: const Color(0xFF171C24), padding: const EdgeInsets.fromLTRB(12, 8, 12, 12), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
    Row(children: [const Text('OBJECTS', style: TextStyle(fontSize: 10, letterSpacing: 1, color: Colors.white60, fontWeight: FontWeight.bold)), const Spacer(), Text('${widget.project.items.length} items', style: const TextStyle(fontSize: 10, color: Colors.white54)), if (selected != null) IconButton(visualDensity: VisualDensity.compact, onPressed: _removeSelected, icon: const Icon(Icons.delete_outline, color: Colors.redAccent, size: 19))]),
    if (widget.project.items.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: Text('Add a character, background or prop from the library.', style: TextStyle(fontSize: 11, color: Colors.white54))) else SizedBox(height: 42, child: ListView(scrollDirection: Axis.horizontal, children: widget.project.items.map((item) => Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(item.name, style: const TextStyle(fontSize: 10)), selected: _selectedId == item.id, onSelected: (_) => setState(() => _selectedId = item.id)))).toList())),
    if (selected != null && selected.kind != 'background') Row(children: [const Text('Size', style: TextStyle(fontSize: 11)), Expanded(child: Slider(value: selected.scale.clamp(.3, 1.8), min: .3, max: 1.8, onChanged: _changeScale)), Text('${selected.scale.toStringAsFixed(1)}×', style: const TextStyle(fontSize: 10))]),
    if (selected != null && selected.kind == 'character' && selected.source.startsWith('char_')) ...[
      const Divider(height: 12),
      Row(children: [
        const Icon(Icons.accessibility_new, size: 16, color: Colors.tealAccent),
        const SizedBox(width: 6),
        const Text('CHARACTER RIG', style: TextStyle(fontSize: 10, letterSpacing: 1, fontWeight: FontWeight.bold)),
        const Spacer(),
        Text(_previewing ? 'Preview running' : 'Preview stopped', style: const TextStyle(fontSize: 9, color: Colors.white54)),
      ]),
      const SizedBox(height: 5),
      Row(children: [
        Expanded(child: _rigDropdown(label: 'Motion', value: _motions.contains(selected.motion) ? selected.motion : 'Idle', values: _motions, onChanged: _setCharacterMotion)),
        const SizedBox(width: 8),
        Expanded(child: _rigDropdown(label: 'Expression', value: _expressions.contains(selected.expression) ? selected.expression : 'Neutral', values: _expressions, onChanged: _setCharacterExpression)),
      ]),
      const Padding(padding: EdgeInsets.only(top: 4), child: Text('Built-in characters use the procedural 2D starter rig. Imported flat images are not auto-rigged.', style: TextStyle(fontSize: 9, color: Colors.white54))),
    ],
  ]));

  Widget _rigDropdown({required String label, required String value, required List<String> values, required ValueChanged<String?> onChanged}) =>
      DropdownButtonFormField<String>(
        value: value,
        isExpanded: true,
        decoration: InputDecoration(labelText: label, isDense: true, contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7), border: OutlineInputBorder(borderRadius: BorderRadius.circular(8))),
        style: const TextStyle(fontSize: 11, color: Colors.white),
        dropdownColor: const Color(0xFF252D38),
        items: values.map((value) => DropdownMenuItem(value: value, child: Text(value, style: const TextStyle(fontSize: 11)))).toList(),
        onChanged: onChanged,
      );

  void _message(String value) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
}

class _BlankStage extends StatelessWidget {
  const _BlankStage();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _BlankPainter());
}
class _BlankPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = const Color(0xFF242B35);
    canvas.drawRect(Offset.zero & size, p);
    p.color = const Color(0xFF303946);
    for (var y = 0.0; y < size.height; y += 24) { canvas.drawLine(Offset(0,y), Offset(size.width,y), p); }
    for (var x = 0.0; x < size.width; x += 24) { canvas.drawLine(Offset(x,0), Offset(x,size.height), p); }
  }
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
