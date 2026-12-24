import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:autotest_kit/src/config/config_src.dart';
import 'replay_pace.dart';

/// Tester's replay HUD choices (speed, pause-on-failure, strict match) so they
/// survive app restarts instead of resetting to defaults every run.
class ReplayPrefs {
  const ReplayPrefs({
    this.pace = ReplayPace.fast,
    this.pauseOnFailure = true,
    this.strictMatch = false,
  });

  final ReplayPace pace;
  final bool pauseOnFailure;
  final bool strictMatch;
}

class ReplayPrefsStore {
  const ReplayPrefsStore(this._config);

  final AutoTestKitConfig _config;

  Future<File> _file() async {
    final Directory dir = await _config.resolveStorageDirectory();
    return File('${dir.path}${Platform.pathSeparator}replay_prefs.json');
  }

  Future<ReplayPrefs?> load() async {
    try {
      final File f = await _file();
      if (!f.existsSync()) return null;
      final Object? raw = jsonDecode(await f.readAsString());
      if (raw is! Map) return null;
      final String paceName = raw['pace'] is String ? raw['pace']! as String : '';
      return ReplayPrefs(
        pace: ReplayPace.values.firstWhere(
          (ReplayPace p) => p.name == paceName,
          orElse: () => ReplayPace.fast,
        ),
        pauseOnFailure: raw['pauseOnFailure'] is bool
            ? raw['pauseOnFailure']! as bool
            : true,
        strictMatch:
            raw['strictMatch'] is bool ? raw['strictMatch']! as bool : false,
      );
    } on Object catch (e) {
      debugPrint('[AUTOTEST] load replay prefs failed: $e');
      return null;
    }
  }

  Future<void> save(ReplayPrefs prefs) async {
    try {
      final File f = await _file();
      await f.writeAsString(
        jsonEncode(<String, Object>{
          'pace': prefs.pace.name,
          'pauseOnFailure': prefs.pauseOnFailure,
          'strictMatch': prefs.strictMatch,
        }),
      );
    } on Object catch (e) {
      debugPrint('[AUTOTEST] save replay prefs failed: $e');
    }
  }
}
