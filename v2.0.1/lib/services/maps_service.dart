import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/stop.dart';

enum MapsProvider {
  google('Google Maps', 10),
  apple('Apple Maps', 14);

  const MapsProvider(this.label, this.maxStops);
  final String label;
  final int maxStops;
}

class MapsService {
  static const _channel = MethodChannel('bezorgroute/maps');

  static Uri makeUrl(
    List<DeliveryStop> stops, {
    MapsProvider provider = MapsProvider.google,
    bool useCoordinates = false,
  }) {
    if (stops.isEmpty || stops.length > provider.maxStops) {
      throw ArgumentError(
        'Gebruik 1 t/m ${provider.maxStops} stops voor ${provider.label}.',
      );
    }
    String point(DeliveryStop s) =>
        useCoordinates ? s.mapsDestination : s.fullAddress;
    if (stops.any((s) => point(s).contains('|') || point(s).trim().isEmpty)) {
      throw ArgumentError(
        'Ongeldige bestemming. Controleer verticale strepen in het adres.',
      );
    }
    final waypoints = stops.take(stops.length - 1).map(point).toList();
    if (provider == MapsProvider.apple) {
      // Repeated waypoint keys, not a single pipe-separated value.
      return Uri.https('maps.apple.com', '/directions', <String, dynamic>{
        'mode': 'driving',
        'destination': point(stops.last),
        if (waypoints.isNotEmpty) 'waypoint': waypoints,
      });
    }
    final uri = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'travelmode': 'driving',
      'dir_action': 'navigate',
      'destination': point(stops.last),
      if (waypoints.isNotEmpty) 'waypoints': waypoints.join('|'),
    });
    if (uri.toString().length > 2048) {
      throw ArgumentError(
        'Google Maps-link is te lang. Kies een kleinere groep.',
      );
    }
    return uri;
  }

  /// Never silently fall back to a browser for a multistop route.
  static Future<void> open(
    List<DeliveryStop> stops, {
    MapsProvider provider = MapsProvider.google,
    bool useCoordinates = false,
  }) async {
    final uri = makeUrl(
      stops,
      provider: provider,
      useCoordinates: useCoordinates,
    );
    if (Platform.isAndroid && provider == MapsProvider.google) {
      try {
        final ok = await _channel.invokeMethod<bool>('open', {
          'url': uri.toString(),
        });
        if (ok == true) return;
      } on MissingPluginException {
        // Setup must install the Android override for guaranteed app launch.
      } on PlatformException {
        // Do not open the browser: it may silently truncate waypoints.
      }
      throw StateError(
        'Google Maps-app niet beschikbaar. Installeer of activeer Google Maps.',
      );
    }
    if (Platform.isAndroid && provider == MapsProvider.apple) {
      throw StateError(
        'Apple Maps-navigatie vereist een iPhone. Je kunt de link wel kopiëren.',
      );
    }
    final opened = await launchUrl(
      uri,
      mode: LaunchMode.externalNonBrowserApplication,
    );
    if (!opened) {
      throw StateError('${provider.label} kon niet als app worden geopend.');
    }
  }
}
