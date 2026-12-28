import 'package:material_ui/material_ui.dart';
import '../models/stop.dart';
import 'modal_lifecycle.dart';

Future<DeliveryStop?> editStopDialog(BuildContext context, DeliveryStop stop) {
  String? boxesError;
  String? formError;
  var hub = stop.isHub;
  return showSettledDialog<DeliveryStop>(
    context: context,
    builder: (_) => ModalForm<DeliveryStop>(
      initialValues: [
        stop.street,
        stop.house,
        stop.addition,
        stop.postcode,
        stop.city,
        stop.note,
        stop.boxes?.toString() ?? '',
        stop.time,
        stop.floor,
      ],
      builder: (context, controllers, close) {
        final street = controllers[0];
        final house = controllers[1];
        final addition = controllers[2];
        final postcode = controllers[3];
        final city = controllers[4];
        final note = controllers[5];
        final boxes = controllers[6];
        final time = controllers[7];
        final floor = controllers[8];
        return StatefulBuilder(
          builder: (ctx, redraw) {
            Widget field(
              TextEditingController controller,
              String label, {
              TextInputType? keyboard,
            }) => TextField(
              controller: controller,
              keyboardType: keyboard,
              onChanged: controller == boxes && boxesError != null
                  ? (_) => redraw(() => boxesError = null)
                  : null,
              decoration: InputDecoration(
                labelText: label,
                errorText: controller == boxes ? boxesError : null,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            );
            return AlertDialog(
              title: Text('Stop ${stop.number} aanpassen'),
              scrollable: true,
              content: SizedBox(
                width: 480,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    field(street, hub ? 'Hub / locatie' : 'Straat'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: field(house, 'Huisnummer')),
                        const SizedBox(width: 8),
                        Expanded(child: field(addition, 'Toevoeging')),
                      ],
                    ),
                    const SizedBox(height: 10),
                    field(floor, 'Verdieping (bijv. 3 hoog)'),
                    const SizedBox(height: 10),
                    field(postcode, 'Postcode'),
                    const SizedBox(height: 10),
                    field(city, 'Woonplaats'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(child: field(time, 'Tijd')),
                        const SizedBox(width: 8),
                        Expanded(
                          child: field(
                            boxes,
                            'Dozen',
                            keyboard: TextInputType.number,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    field(note, 'Notitie / instructie'),
                    if (stop.sourceLine.isNotEmpty)
                      ExpansionTile(
                        title: const Text('Oorspronkelijke regel'),
                        children: [SelectableText(stop.sourceLine)],
                      ),
                    CheckboxListTile(
                      title: const Text('Dit is de hub, geen bezorgstop'),
                      value: hub,
                      onChanged: (v) => redraw(() => hub = v ?? false),
                    ),
                  ],
                ),
              ),
              actions: [
                if (formError != null)
                  Text(
                    formError!,
                    style: TextStyle(color: Theme.of(ctx).colorScheme.error),
                  ),
                TextButton(
                  onPressed: () => close(null),
                  child: const Text('Annuleren'),
                ),
                FilledButton(
                  onPressed: () {
                    final count = boxes.text.trim().isEmpty
                        ? null
                        : int.tryParse(boxes.text.trim());
                    if (boxes.text.trim().isNotEmpty &&
                        (count == null || count < 0)) {
                      redraw(
                        () => boxesError = 'Vul een geheel getal vanaf 0 in.',
                      );
                      return;
                    }
                    final pc = postcode.text.replaceAll(' ', '').toUpperCase();
                    if (street.text.trim().isEmpty ||
                        (!hub &&
                            (!RegExp(
                                  r'^[1-9]\d{0,4}$',
                                ).hasMatch(house.text.trim()) ||
                                !RegExp(r'^[1-9]\d{3}[A-Z]{2}$').hasMatch(pc) ||
                                city.text.trim().isEmpty))) {
                      redraw(
                        () => formError =
                            'Controleer straat, huisnummer, postcode en plaats.',
                      );
                      return;
                    }
                    if (time.text.trim().isNotEmpty &&
                        !RegExp(
                          r'^(?:[01]?\d|2[0-3]):[0-5]\d$',
                        ).hasMatch(time.text.trim())) {
                      redraw(
                        () => formError = 'Gebruik uu:mm of laat de tijd leeg.',
                      );
                      return;
                    }
                    // Snapshot the data before dropping focus. The controller
                    // remains alive until the dialog actually leaves the tree.
                    close(
                      stop.copyWith(
                        street: street.text.trim(),
                        house: house.text.trim(),
                        addition: addition.text.trim(),
                        floor: floor.text.trim(),
                        postcode: postcode.text
                            .replaceAll(' ', '')
                            .toUpperCase(),
                        city: city.text.trim(),
                        time: time.text.trim(),
                        note: note.text.trim(),
                        boxes: count,
                        clearBoxes: count == null,
                        isHub: hub,
                        clearCoordinates: true,
                        check: AddressCheck.unchecked,
                        checkMessage: 'Gewijzigd: controleer opnieuw via PDOK.',
                      ),
                    );
                  },
                  child: const Text('Opslaan'),
                ),
              ],
            );
          },
        );
      },
    ),
  );
}
