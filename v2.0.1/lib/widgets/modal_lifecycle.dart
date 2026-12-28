import 'package:material_ui/material_ui.dart';

// Wait for the route's exit transition before opening another modal or
// updating the underlying screen. The controllers belong to ModalForm,
// not to the function that awaits the route result.
Future<T?> showSettledDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  final route = DialogRoute<T>(
    context: context,
    builder: builder,
    barrierDismissible: barrierDismissible,
    themes: InheritedTheme.capture(from: context, to: navigator.context),
  );
  final result = await navigator.push<T>(route);
  await route.completed;
  return result;
}

Future<T?> showSettledBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isScrollControlled = false,
  bool showDragHandle = false,
}) async {
  ModalRoute<dynamic>? route;
  final result = await showModalBottomSheet<T>(
    context: context,
    isScrollControlled: isScrollControlled,
    showDragHandle: showDragHandle,
    builder: (ctx) {
      route ??= ModalRoute.of(ctx);
      return builder(ctx);
    },
  );
  await route?.completed;
  return result;
}

typedef ModalFormBuilder<T> =
    Widget Function(
      BuildContext context,
      List<TextEditingController> controllers,
      Future<void> Function(T? result) close,
    );

/// Own text controllers for exactly as long as their fields exist, even if
/// the user dismisses the modal by tapping outside or pressing Back.
class ModalForm<T> extends StatefulWidget {
  const ModalForm({
    super.key,
    required this.initialValues,
    required this.builder,
  });

  final List<String> initialValues;
  final ModalFormBuilder<T> builder;

  @override
  State<ModalForm<T>> createState() => _ModalFormState<T>();
}

class _ModalFormState<T> extends State<ModalForm<T>> {
  late final List<TextEditingController> _controllers;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controllers = [
      for (final value in widget.initialValues)
        TextEditingController(text: value),
    ];
  }

  Future<void> _close(T? result) async {
    if (!mounted || _closing) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    final navigator = Navigator.of(context);
    final view = View.of(context);

    // Take focus away from the editor before dismantling its widget tree.
    // The IME can continue reporting window inset changes during dismissal.
    setState(() => _closing = true);
    FocusManager.instance.primaryFocus?.unfocus();
    await WidgetsBinding.instance.endOfFrame;
    // Wait for the keyboard inset to disappear, but never block saving
    // indefinitely on an OEM keyboard, floating keyboard or lost metrics.
    for (
      var i = 0;
      i < 38 && mounted && route.isCurrent && view.viewInsets.bottom > 0;
      i++
    ) {
      await Future<void>.delayed(const Duration(milliseconds: 16));
    }
    if (!mounted) return;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    if (!route.isCurrent || !navigator.mounted) {
      setState(() => _closing = false);
      return;
    }
    navigator.pop<T>(result);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: _closing,
    child: widget.builder(context, _controllers, _close),
  );

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }
}
