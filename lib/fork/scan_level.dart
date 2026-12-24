import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The owner's usual class level (white easiest, black hardest). It is the starting point for every scanned
/// programme; any single exercise can still be set to the level that was actually done.
class ScanLevel {
  ScanLevel._();
  static final instance = ScanLevel._();
  static const all = ['white', 'grey', 'black'];

  final value = ValueNotifier<String>('white');
  Future<void>? _loading;

  Future<void> ensureLoaded() => _loading ??= () async {
        try {
          final l = (await SharedPreferences.getInstance()).getString('scan_level');
          if (l != null && all.contains(l)) value.value = l;
        } catch (_) {}
      }();

  Future<void> set(String l) async {
    if (!all.contains(l)) return;
    value.value = l;
    try {
      (await SharedPreferences.getInstance()).setString('scan_level', l);
    } catch (_) {}
  }
}
