import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;

/// Both local builds (x.y.z+N) and Actions releases (vX.Y.Z-build.N).
class AppVersion implements Comparable<AppVersion> {
  const AppVersion(this.major, this.minor, this.patch, this.build);
  final int major, minor, patch, build;

  static final _pattern = RegExp(
    r'^v?(\d{1,8})\.(\d{1,8})\.(\d{1,8})(?:(?:-build\.|\+)(\d{1,10}))?$',
  );

  static AppVersion? parse(String value) {
    final parts = _pattern.firstMatch(value);
    if (parts == null) return null;
    return AppVersion(
      int.parse(parts[1]!),
      int.parse(parts[2]!),
      int.parse(parts[3]!),
      int.parse(parts[4] ?? '0'),
    );
  }

  String get name => '$major.$minor.$patch';
  String get label => build == 0 ? name : '$name · build $build';

  @override
  int compareTo(AppVersion other) {
    if (major != other.major) return major.compareTo(other.major);
    if (minor != other.minor) return minor.compareTo(other.minor);
    if (patch != other.patch) return patch.compareTo(other.patch);
    return build.compareTo(other.build);
  }

  // Local and CI builds use different numbering and may have different
  // signing keys. Don't recommend the same version just for moving to CI.
  bool newerThan(AppVersion installed) =>
      compareTo(installed) > 0 &&
      (name != installed.name ||
          (installed.build >= 10000) == (build >= 10000));

  static Future<AppVersion?> installed() async {
    const channel = OptionalMethodChannel('bezorgroute/app');
    return parse(await channel.invokeMethod<String>('version') ?? '');
  }
}

class GitHubReleases {
  GitHubReleases({this._client});
  final http.Client? _client;
  static const repository = 'StijnvdMade/bezorgroute';
  static const page = 'https://github.com/$repository/releases';

  // /latest omits the pre-releases used for test APKs in this project.
  Future<String?> latestTag() async {
    final uri = Uri.https('api.github.com', '/repos/$repository/releases', {
      'per_page': '50',
    });
    const headers = {
      'Accept': 'application/vnd.github+json',
      'User-Agent': 'BezorgRoute-Android',
    };
    final response =
        await (_client?.get(uri, headers: headers) ??
                http.get(uri, headers: headers))
            .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw const FormatException('GitHub unavailable');
    }
    final rows = jsonDecode(utf8.decode(response.bodyBytes));
    if (rows is! List) throw const FormatException();
    AppVersion? latest;
    String? tag;
    for (final row in rows) {
      if (row is! Map || row['draft'] != false) continue;
      final assets = row['assets'];
      if (assets is! List ||
          !assets.any(
            (a) =>
                a is Map &&
                a['state'] == 'uploaded' &&
                a['size'] is int &&
                a['size'] > 0 &&
                a['name'] is String &&
                a['name'].toLowerCase().endsWith('.apk'),
          )) {
        continue;
      }
      final name = row['tag_name'];
      if (name is! String) continue;
      final version = AppVersion.parse(name);
      if (version != null &&
          (latest == null || version.compareTo(latest) > 0)) {
        latest = version;
        tag = name;
      }
    }
    return tag;
  }
}
