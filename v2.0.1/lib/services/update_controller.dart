import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'github_releases.dart';

enum UpdateStatus { idle, checking, current, available, unavailable, empty }

/// A failed background check must never interfere with a route or an import.
class UpdateController extends ChangeNotifier {
  UpdateController({
    GitHubReleases? releases,
    Future<AppVersion?> Function()? version,
  }) : _releases = releases ?? GitHubReleases(),
       _readVersion = version ?? AppVersion.installed;

  final GitHubReleases _releases;
  final Future<AppVersion?> Function() _readVersion;
  static const _enabledKey = 'release_check_enabled';
  static const _lastKey = 'release_check_time';
  static const _tagKey = 'release_tag';
  static const _dismissKey = 'release_dismissed';
  static const interval = Duration(hours: 6);
  SharedPreferences? _store;
  AppVersion? installed;
  AppVersion? available;
  String? tag;
  String? _dismissed;
  bool enabled = true;
  bool saving = false;
  UpdateStatus status = UpdateStatus.idle;
  int _request = 0;
  bool _closed = false;
  DateTime? _lastAttempt;

  bool get showBanner => enabled && available != null && tag != _dismissed;
  bool get ready => _store != null && !saving;

  Future<void> start() async {
    try {
      final store = await SharedPreferences.getInstance();
      if (_closed) return;
      enabled = store.getBool(_enabledKey) ?? true;
      _dismissed = store.getString(_dismissKey);
      installed = await _readVersion();
      if (_closed) return;
      _store = store;
      if (enabled && installed != null) {
        _apply(store.getString(_tagKey));
        await check();
      }
    } catch (_) {
      status = UpdateStatus.unavailable;
    }
    if (!_closed) notifyListeners();
  }

  void _apply(String? latestTag) {
    tag = latestTag;
    final latest = AppVersion.parse(tag ?? '');
    available = latest != null && latest.newerThan(installed!) ? latest : null;
    status = available != null
        ? UpdateStatus.available
        : latest == null
        ? UpdateStatus.empty
        : UpdateStatus.current;
  }

  Future<void> check({bool manual = false}) async {
    final store = _store;
    if (_closed || store == null || saving || status == UpdateStatus.checking) {
      return;
    }
    if (!manual && !enabled) return;
    if (installed == null) {
      status = UpdateStatus.unavailable;
      notifyListeners();
      return;
    }
    final now = DateTime.now();
    if (!manual) {
      final last =
          _lastAttempt ??
          DateTime.fromMillisecondsSinceEpoch(store.getInt(_lastKey) ?? 0);
      if (!now.isBefore(last) && now.difference(last) < interval) return;
    }
    _lastAttempt = now;
    final request = ++_request;
    status = UpdateStatus.checking;
    notifyListeners();
    try {
      final latestTag = await _releases.latestTag();
      if (_closed || request != _request) return;
      _apply(latestTag);
      await store.setString(_tagKey, latestTag ?? '');
      await store.setInt(_lastKey, now.millisecondsSinceEpoch);
    } catch (_) {
      if (_closed || request != _request) return;
      status = UpdateStatus.unavailable;
    }
    if (!_closed && request == _request) notifyListeners();
  }

  Future<bool> setEnabled(bool value) async {
    if (!ready || _closed) return false;
    saving = true;
    ++_request;
    status = UpdateStatus.idle;
    notifyListeners();
    try {
      if (!await _store!.setBool(_enabledKey, value)) return false;
      enabled = value;
      available = null;
    } catch (_) {
      return false;
    } finally {
      saving = false;
      if (!_closed) notifyListeners();
    }
    if (value && !_closed) await check(manual: true);
    return true;
  }

  Future<void> dismiss() async {
    if (tag == null || _closed) return;
    _dismissed = tag;
    notifyListeners();
    try {
      await _store?.setString(_dismissKey, tag!);
    } catch (_) {
      // The dismissal still applies to the current session.
    }
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
