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
                      'Route-instellingen',
                      style: Theme.of(ctx).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 20),
                    DropdownButtonFormField<MapsProvider>(
                      initialValue: provider,
                      decoration: const InputDecoration(
                        labelText: 'Navigatie-app',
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
                      'Stops per route: ${size.toInt()} / ${provider.maxStops}',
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
                            ? 'Op Android kun je Apple Maps-links kopiëren voor een iPhone.'
                            : 'Voor meerdere stops is iOS 18.4 of nieuwer nodig.',
                      ),
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('GPS-coördinaten gebruiken'),
                      subtitle: const Text(
                        'Alleen bij een exact PDOK-gevalideerd adres.',
                      ),
                      value: coords,
                      onChanged: (v) => redraw(() => coords = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Hub als aparte eindbestemming tonen'),
                      subtitle: const Text(
                        'De hub wordt nooit automatisch meegenomen in bezorggroepen.',
                      ),
                      value: hub,
                      onChanged: (v) => redraw(() => hub = v),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: expectedStopsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Verwacht aantal bezorgstops (zonder hub)',
                        isDense: true,
                      ),
                    ),
                    TextField(
                      controller: expectedBoxesController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Verwacht totaal dozen (optioneel)',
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
                              const SnackBar(
                                content: Text('Ongeldig verwacht totaal.'),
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
                        child: const Text('Instellingen opslaan'),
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
