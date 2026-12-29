import 'dart:convert';

class StudioItem {
  StudioItem({
    required this.id,
    required this.name,
    required this.kind,
    required this.source,
    this.x = 0.5,
    this.y = 0.5,
    this.scale = 1,
    this.rotation = 0,
    this.motion = 'Idle',
    this.expression = 'Neutral',
    List<StudioKeyframe>? keyframes,
  }) : keyframes = keyframes ?? []; 

  final String id;
  final String name;
  final String kind; // character, background, prop
  final String source; // builtin key or local file path
  double x;
  double y;
  double scale;
  double rotation;
  String motion;
  String expression;
  final List<StudioKeyframe> keyframes;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind,
        'source': source,
        'x': x,
        'y': y,
        'scale': scale,
        'rotation': rotation,
        'motion': motion,
        'expression': expression,
        'keyframes': keyframes.map((frame) => frame.toJson()).toList(),
      };

  factory StudioItem.fromJson(Map<String, dynamic> json) => StudioItem(
        id: json['id'] as String,
        name: json['name'] as String,
        kind: json['kind'] as String,
        source: json['source'] as String,
        x: (json['x'] as num?)?.toDouble() ?? .5,
        y: (json['y'] as num?)?.toDouble() ?? .5,
        scale: (json['scale'] as num?)?.toDouble() ?? 1,
        rotation: (json['rotation'] as num?)?.toDouble() ?? 0,
        motion: json['motion'] as String? ?? 'Idle',
        expression: json['expression'] as String? ?? 'Neutral',
        keyframes: (json['keyframes'] as List<dynamic>? ?? []).map((e) => StudioKeyframe.fromJson(e as Map<String, dynamic>)).toList(),
      );
}

class StudioProject {
  StudioProject({required this.id, required this.name, DateTime? updatedAt})
      : updatedAt = updatedAt ?? DateTime.now();

  final String id;
  String name;
  DateTime updatedAt;
  List<StudioItem> items = [];
  List<StudioAudioClip> audioClips = [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'updatedAt': updatedAt.toIso8601String(),
        'items': items.map((item) => item.toJson()).toList(),
        'audioClips': audioClips.map((clip) => clip.toJson()).toList(),
      };

  factory StudioProject.fromJson(Map<String, dynamic> json) {
    final project = StudioProject(
      id: json['id'] as String,
      name: json['name'] as String,
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? ''),
    );
    project.items = (json['items'] as List<dynamic>? ?? [])
        .map((item) => StudioItem.fromJson(item as Map<String, dynamic>))
        .toList();
    project.audioClips = (json['audioClips'] as List<dynamic>? ?? [])
        .map((clip) => StudioAudioClip.fromJson(clip as Map<String, dynamic>))
        .toList();
    return project;
  }

  String encode() => jsonEncode(toJson());
  static StudioProject decode(String value) =>
      StudioProject.fromJson(jsonDecode(value) as Map<String, dynamic>);
}


/// A saved pose/property snapshot at a point on the project timeline.
class StudioKeyframe {
  StudioKeyframe({required this.timeMs, required this.x, required this.y, required this.scale, required this.rotation, required this.motion, required this.expression});
  final int timeMs;
  final double x, y, scale, rotation;
  final String motion, expression;
  Map<String, dynamic> toJson() => {'timeMs': timeMs, 'x': x, 'y': y, 'scale': scale, 'rotation': rotation, 'motion': motion, 'expression': expression};
  factory StudioKeyframe.fromJson(Map<String, dynamic> j) => StudioKeyframe(
    timeMs: (j['timeMs'] as num).toInt(), x: (j['x'] as num).toDouble(), y: (j['y'] as num).toDouble(),
    scale: (j['scale'] as num).toDouble(), rotation: (j['rotation'] as num).toDouble(),
    motion: j['motion'] as String? ?? 'Idle', expression: j['expression'] as String? ?? 'Neutral');
}


/// Audio file placed on the project timeline. Paths point to app-private copies.
class StudioAudioClip {
  StudioAudioClip({required this.id, required this.name, required this.path, this.startMs = 0, this.durationMs = 0, this.volume = 1.0});
  final String id;
  final String name;
  final String path;
  int startMs;
  int durationMs;
  double volume;
  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'path': path, 'startMs': startMs, 'durationMs': durationMs, 'volume': volume};
  factory StudioAudioClip.fromJson(Map<String, dynamic> j) => StudioAudioClip(
    id: j['id'] as String, name: j['name'] as String, path: j['path'] as String,
    startMs: (j['startMs'] as num?)?.toInt() ?? 0, durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
    volume: (j['volume'] as num?)?.toDouble() ?? 1.0);
}
