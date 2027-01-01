import 'package:flex_color_picker/flex_color_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_ext.dart';

typedef OkResponseColorPicker = void Function(Color selectedColor, bool dynamicColorStatus);

void showColorPickerWithDynamic({
  required BuildContext context,
  required Color? currentColor,
  required OkResponseColorPicker onOkPressed,
}) {
  showDialog(
    context: context,
    builder: (context) => Dialog(
      child: _ColorPickerWithDynamic(currentColor: currentColor, onOkPressed: onOkPressed),
    ),
  );
}

class _ColorPickerWithDynamic extends StatefulWidget {
  const _ColorPickerWithDynamic({required this.currentColor, required this.onOkPressed});

  final Color? currentColor;
  final OkResponseColorPicker onOkPressed;

  @override
  State<_ColorPickerWithDynamic> createState() => _ColorPickerWithDynamicState();
}

class _ColorPickerWithDynamicState extends State<_ColorPickerWithDynamic> {
  late Color? selectedColor;
  late bool isDynamic;

  @override
  void initState() {
    super.initState();
    selectedColor = widget.currentColor;
    isDynamic = widget.currentColor == null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              Switch(value: isDynamic, onChanged: (_) => setState(() => isDynamic = !isDynamic)),
              const SizedBox(width: 8),
              Text(l10n.commonUseDynamicTheme),
            ],
          ),
        ),
        if (!isDynamic)
          ColorPicker(
            color: selectedColor ?? Colors.white,
            onColorChanged: (color) => setState(() => selectedColor = color),
            width: 40,
            height: 40,
            borderRadius: 4,
            spacing: 5,
            runSpacing: 5,
            enableShadesSelection: false,
            heading: Text(l10n.commonSelectColor),
            pickersEnabled: const <ColorPickerType, bool>{ColorPickerType.primary: false},
          ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
              TextButton(
                onPressed: isDynamic || selectedColor != null
                    ? () {
                        if (selectedColor != null) widget.onOkPressed(selectedColor!, isDynamic);
                        Navigator.of(context).pop();
                      }
                    : null,
                child: Text(l10n.commonOk),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

void showColorPicker({
  required BuildContext context,
  required Color? currentColor,
  required ValueChanged<Color> onOkPressed,
}) {
  showDialog(
    context: context,
    builder: (context) => Dialog(
      child: ColorPaletteSelector(currentColor: currentColor, onColorSelected: onOkPressed),
    ),
  );
}

class ColorPaletteSelector extends StatefulWidget {
  const ColorPaletteSelector({super.key, required this.currentColor, required this.onColorSelected});

  final Color? currentColor;
  final ValueChanged<Color> onColorSelected;

  @override
  State<ColorPaletteSelector> createState() => _ColorPaletteSelectorState();
}

class _ColorPaletteSelectorState extends State<ColorPaletteSelector> {
  late Color? selectedColor;

  @override
  void initState() {
    super.initState();
    selectedColor = widget.currentColor;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ColorPicker(
          color: selectedColor ?? Colors.blue,
          onColorChanged: (color) => setState(() => selectedColor = color),
          width: 35,
          height: 35,
          borderRadius: 4,
          spacing: 5,
          runSpacing: 5,
          enableTonalPalette: true,
          subheading: Text(l10n.commonSelectColorShade),
          tonalSubheading: Text(l10n.commonSelectTonalShade),
          pickersEnabled: const <ColorPickerType, bool>{
            ColorPickerType.both: true,
            ColorPickerType.primary: false,
            ColorPickerType.accent: false,
            ColorPickerType.bw: false,
            ColorPickerType.wheel: true,
          },
        ),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.commonCancel)),
              TextButton(
                onPressed: () {
                  if (selectedColor != null) widget.onColorSelected(selectedColor!);
                  Navigator.of(context).pop();
                },
                child: Text(l10n.commonOk),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
