import 'dart:convert';

import '../../domain/clicker/clicker_state.dart';
import '../local/app_database.dart';

/// The Fat Clicker game, kept on this device in the settings table.
class ClickerStore {
  ClickerStore(this.db);
  final AppDatabase db;

  static const key = 'fat_clicker';

  static ClickerState decode(String? value) {
    if (value == null) return ClickerState();
    try {
      return ClickerState.fromJson(jsonDecode(value) as Map<String, dynamic>);
    } catch (_) {
      return ClickerState();
    }
  }

  Future<ClickerState> load() async => decode(await db.getSetting(key));

  Future<void> save(ClickerState state) => db.setSetting(key, jsonEncode(state.toJson()));
}
