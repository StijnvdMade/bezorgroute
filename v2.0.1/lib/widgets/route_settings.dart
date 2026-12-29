import '../language.dart';

import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../services/maps_service.dart';
import 'modal_lifecycle.dart';

typedef RouteSettings = (MapsProvider, int, bool, bool, int?, int?);

Future<RouteSettings?> editSettings(
  BuildContext context,
  RouteSettings current,
) {
  final (
    initialProvider,
    batchSize,
    useCoordinates,
    includeHub,
    expectedStops,
    expectedBoxes,
  ) = current;
  var provider = initialProvider;
  var size = batchSize.toDouble();
  var coords = useCoordinates;
  var hub = includeHub;
  return showSettledBottomSheet<RouteSettings>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ModalForm<RouteSettings>(
      initialValues: [
        expectedStops?.toString() ?? '',
        expectedBoxes?.toString() ?? '',
      ],
      builder: (formContext, fields, close) {
        final expectedStopsController = fields[0];
        final expectedBoxesController = fields[1];
        return StatefulBuilder(
          builder: (ctx, redraw) => SafeArea(
            child: SingleChildScrollView(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  20 + MediaQuery.viewInsetsOf(ctx).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Route-instellingen', 'Route settings'),
                      style: Theme.of(ctx).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<MapsProvider>(
                      initialValue: provider,
                      decoration: InputDecoration(
                        labelText: context.tr(
                          'Navigatie-app',
                          'Navigation app',
                        ),
                        border: OutlineInputBorder(),
                      ),
                      items: MapsProvider.values
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(p.label),
                            ),
                          )
                          .toList(),
                      onChanged: (p) {
                        if (p != null) {
                          redraw(() {
                            provider = p;
                            size = p.maxStops.toDouble();
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr(
                        'Stops per route: ${size.toInt()} / ${provider.maxStops}',
                        'Stops per route · ${size.toInt()} / ${provider.maxStops}',
                      ),
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                    Slider(
                      value: size,
                      min: 1,
                      max: provider.maxStops.toDouble(),
                      divisions: provider.maxStops - 1,
                      label: size.toInt().toString(),
                      onChanged: (v) => redraw(() => size = v),
                    ),
                    if (provider == MapsProvider.apple)
                      Text(
                        Platform.isAndroid
                            ? context.tr(
                                'Op Android kun je Apple Maps-links kopiëren voor een iPhone.',
                                'On Android you can copy Apple Maps links for an iPhone.',
                              )
                            : context.tr(
                                'Voor meerdere stops is iOS 18.4 of nieuwer nodig.',
                                'Multiple stops require iOS 18.4 or later.',
                              ),
                      ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        context.tr(
                          'GPS-coördinaten gebruiken',
                          'Use GPS coordinates',
                        ),
                      ),
                      subtitle: Text(
                        context.tr(
                          'Standaard gaan volledige adressen naar Maps. Zet dit aan voor coördinaten bij exacte PDOK-matches.',
                          'Off by default. When enabled, only exact PDOK matches use coordinates. Other stops use the full address.',
                        ),
                      ),
                      value: coords,
                      onChanged: (v) => redraw(() => coords = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        context.tr(
                          'Hub als aparte eindbestemming tonen',
                          'Show the hub as a separate final destination',
                        ),
                      ),
                      subtitle: Text(
                        context.tr(
                          'De hub wordt nooit automatisch meegenomen in bezorggroepen.',
                          'The hub is never added to delivery groups automatically.',
                        ),
                      ),
                      value: hub,
                      onChanged: (v) => redraw(() => hub = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: expectedStopsController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: context.tr(
                          'Verwacht aantal bezorgstops (zonder hub)',
                          'Expected delivery stops (excluding hub)',
                        ),
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: expectedBoxesController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: context.tr(
                          'Verwacht totaal dozen (optioneel)',
                          'Expected boxes (optional)',
                        ),
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: () async {
                          final totalStops = int.tryParse(
                            expectedStopsController.text.trim(),
                          );
                          final totalBoxes = int.tryParse(
                            expectedBoxesController.text.trim(),
                          );
                          if ((expectedStopsController.text.trim().isNotEmpty &&
                                  (totalStops == null || totalStops < 0)) ||
                              (expectedBoxesController.text.trim().isNotEmpty &&
                                  (totalBoxes == null || totalBoxes < 0))) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              SnackBar(
                                content: Text(
                                  context.tr(
                                    'Ongeldig verwacht totaal.',
                                    'Invalid expected total.',
                                  ),
                                ),
                              ),
                            );
                            return;
                          }
                          await close((
                            provider,
                            size.toInt(),
                            coords,
                            hub,
                            totalStops,
                            totalBoxes,
                          ));
                        },
                        child: Text(
                          context.tr('Instellingen opslaan', 'Save settings'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}
