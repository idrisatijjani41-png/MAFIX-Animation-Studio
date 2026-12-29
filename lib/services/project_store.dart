import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/studio_project.dart';

class ProjectStore {
  Future<Directory> _directory() async {
    final root = await getApplicationDocumentsDirectory();
    final dir = Directory('${root.path}/mafix_projects');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  Future<List<StudioProject>> listProjects() async {
    final dir = await _directory();
    final files = dir
        .listSync()
        .whereType<File>()
        .where((file) => file.path.endsWith('.mafix'))
        .toList();
    final projects = <StudioProject>[];
    for (final file in files) {
      try {
        projects.add(StudioProject.decode(await file.readAsString()));
      } catch (_) {
        // Ignore a damaged project file without preventing the library opening.
      }
    }
    projects.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return projects;
  }

  Future<void> save(StudioProject project) async {
    final dir = await _directory();
    project.updatedAt = DateTime.now();
    final safeName = project.id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${dir.path}/$safeName.mafix');
    await file.writeAsString(jsonEncode(project.toJson()), flush: true);
  }

  Future<void> delete(String id) async {
    final dir = await _directory();
    final safeName = id.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    final file = File('${dir.path}/$safeName.mafix');
    if (await file.exists()) await file.delete();
  }
}
