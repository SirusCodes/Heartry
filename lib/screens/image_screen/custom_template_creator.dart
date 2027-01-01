import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../image_builder/core/image_controller.dart';
import '../../image_builder/core/image_layer.dart';
import '../../image_builder/templates/template.dart';
import '../../image_builder/widgets/page_details.dart';
import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../l10n/l10n_ext.dart';
import 'custom_template_builder.dart';

class CustomTemplateCreator extends StatefulWidget {
  const CustomTemplateCreator({super.key});

  static const String routePath = '/create-template';

  @override
  State<CustomTemplateCreator> createState() => _CustomTemplateCreatorState();
}

class _CustomTemplateCreatorState extends State<CustomTemplateCreator> {
  final _nameController = TextEditingController();
  bool _didInitName = false;

  LayerType _backgroundType = LayerType.solidBackground;
  String? _imageBase64;
  List<LayerType> _overlayTypes = const [];
  LayerType? _frameType;
  double _outerPaddingH = 40.0;
  double _outerPaddingV = 50.0;
  double _innerPaddingH = 16.0;
  double _innerPaddingV = 16.0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_didInitName) {
      _didInitName = true;
      _nameController.text = context.l10n.imageDefaultTemplateName;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  CustomTemplateLayerConfig get _config => CustomTemplateLayerConfig(
    backgroundType: _backgroundType,
    imageBase64: _imageBase64,
    overlayTypes: _overlayTypes,
    frameType: _frameType,
    outerPaddingH: _outerPaddingH,
    outerPaddingV: _outerPaddingV,
    innerPaddingH: _innerPaddingH,
    innerPaddingV: _innerPaddingV,
  );

  Map<String, dynamic> _buildTemplateJson(ImageController controller) {
    return buildCustomTemplateJson(_config, controller);
  }

  Future<void> _saveTemplate() async {
    final l10n = context.l10n;
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.imageTemplateNameRequired)));
      return;
    }

    final saveController = ImageController(
      context: context,
      title: l10n.imagePreviewTitle,
      author: l10n.imagePreviewPoet,
      poem: Delta()..insert(l10n.imagePreviewBody),
    );
    final serialized = _buildTemplateJson(saveController);
    final db = locator<Database>();
    final newId = await db.insertTemplate(
      TemplateModel(name: name, data: json.encode(serialized), isDefault: false, serverVersion: 0, isDirty: true),
    );

    if (mounted) {
      Navigator.pop(context, Template(id: newId, name: name, data: json.encode(serialized), isDefault: false));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = context.l10n;

    final previewController = ImageController(
      context: context,
      title: l10n.imagePreviewTitle,
      author: l10n.imagePreviewPoet,
      poem: Delta()..insert(l10n.imagePreviewBody),
      textStyle: TextStyle(color: colorScheme.onPrimary),
    );

    final layer = buildCustomTemplateLayer(_config, previewController);
    previewController.padding = layer.getPadding();

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.imageCreateTemplateTitle),
        actions: [
          IconButton(
            icon: const Icon(Icons.save_rounded),
            onPressed: _saveTemplate,
            tooltip: l10n.imageSaveTemplateTooltip,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 700;

          final previewWidget = Container(
            color: colorScheme.surfaceContainerHighest.withAlpha(50),
            padding: const EdgeInsets.all(24.0),
            child: Center(
              child: AspectRatio(
                aspectRatio: 9 / 16,
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 16, offset: const Offset(0, 8)),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: FittedBox(
                    fit: BoxFit.contain,
                    child: SizedBox(
                      width: 360,
                      height: 640,
                      child: LayoutBuilder(
                        builder: (context, previewConstraints) {
                          previewController.constraints = previewConstraints;
                          return ListenableBuilder(
                            listenable: previewController,
                            builder: (context, child) => PageDetails(
                              currentPage: 0,
                              // ignore: invalid_use_of_protected_member
                              child: layer.build(context),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );

          final configWidget = SingleChildScrollView(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.imageTemplateIdentityHeading,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('template_name_field'),
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: l10n.imageTemplateNameLabel,
                    prefixIcon: const Icon(Symbols.label_rounded),
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.imageBackgroundStyleHeading,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: [
                    _buildBackgroundChip(l10n.imageStyleSolid, LayerType.solidBackground, Icons.circle_rounded),
                    _buildBackgroundChip(l10n.imageStyleGradient, LayerType.gradientBackground, Icons.gradient_rounded),
                    _buildBackgroundChip(l10n.imageStyleImage, LayerType.imageBackground, Symbols.image_rounded),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.imageOverlayStyleHeading,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: [
                    _buildOverlayChip(l10n.imageStyleNone, const [], Icons.do_not_disturb_on_rounded),

                    _buildOverlayChip(l10n.imageStyleBubble, const [
                      LayerType.bubbleOverlay,
                    ], Icons.bubble_chart_rounded),

                    _buildOverlayChip(l10n.imageStyleBlur, const [LayerType.blurOverlay], Icons.blur_on_rounded),

                    _buildOverlayChip(l10n.imageStyleTranslucent, const [
                      LayerType.translucentOverlay,
                    ], Icons.opacity_rounded),

                    _buildOverlayChip(l10n.imageStyleBlurAndTranslucent, const [
                      LayerType.translucentOverlay,
                      LayerType.blurOverlay,
                    ], Icons.blur_linear_rounded),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.imageFrameStyleHeading,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8.0,
                  runSpacing: 8.0,
                  children: [
                    _buildFrameChip(l10n.imageStyleNone, null, Icons.do_not_disturb_on_rounded),
                    _buildFrameChip(l10n.imageStyleFrostedGlass, LayerType.frostedGlass, Symbols.blur_circular_rounded),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  l10n.imageOuterPaddingHeading,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: colorScheme.primary),
                ),
                const SizedBox(height: 8),
                _buildPaddingSlider(
                  title: l10n.imageHorizontalOuterPadding,
                  value: _outerPaddingH,
                  max: 100,
                  onChanged: (val) => setState(() => _outerPaddingH = val),
                ),
                _buildPaddingSlider(
                  title: l10n.imageVerticalOuterPadding,
                  value: _outerPaddingV,
                  max: 100,
                  onChanged: (val) => setState(() => _outerPaddingV = val),
                ),
                if (_frameType == LayerType.frostedGlass) ...[
                  const SizedBox(height: 24),
                  Text(
                    l10n.imageInnerPaddingHeading,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildPaddingSlider(
                    title: l10n.imageHorizontalInnerPadding,
                    value: _innerPaddingH,
                    max: 50,
                    onChanged: (val) => setState(() => _innerPaddingH = val),
                  ),
                  _buildPaddingSlider(
                    title: l10n.imageVerticalInnerPadding,
                    value: _innerPaddingV,
                    max: 50,
                    onChanged: (val) => setState(() => _innerPaddingV = val),
                  ),
                ],
              ],
            ),
          );

          if (isWide) {
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(flex: 4, child: previewWidget),
                Expanded(flex: 5, child: configWidget),
              ],
            );
          } else {
            return Column(
              children: [
                Expanded(flex: 3, child: previewWidget),
                Expanded(flex: 4, child: configWidget),
              ],
            );
          }
        },
      ),
    );
  }

  bool _areListsEqual(List<LayerType> a, List<LayerType> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Widget _buildBackgroundChip(String label, LayerType value, IconData icon) {
    final isSelected = _backgroundType == value;
    return ChoiceChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) async {
        if (selected) {
          if (value == LayerType.imageBackground) {
            final picker = ImagePicker();
            final picked = await picker.pickImage(
              source: ImageSource.gallery,
              imageQuality: 50,
              maxWidth: 800,
              maxHeight: 800,
            );
            if (picked != null) {
              final bytes = await picked.readAsBytes();
              setState(() {
                _imageBase64 = base64Encode(bytes);
                _backgroundType = LayerType.imageBackground;
              });
            } else {
              // Revert/do not switch background selection, keeping the previous active selection.
            }
          } else {
            setState(() {
              _backgroundType = value;
            });
          }
        }
      },
    );
  }

  Widget _buildOverlayChip(String label, List<LayerType> value, IconData icon) {
    final isSelected = _areListsEqual(_overlayTypes, value);
    return ChoiceChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _overlayTypes = value;
          });
        }
      },
    );
  }

  Widget _buildFrameChip(String label, LayerType? value, IconData icon) {
    final isSelected = _frameType == value;
    return ChoiceChip(
      avatar: Icon(icon, size: 18),
      label: Text(label),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() {
            _frameType = value;
          });
        }
      },
    );
  }

  Widget _buildPaddingSlider({
    required String title,
    required double value,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title, style: const TextStyle(fontSize: 13)),
            Text(
              context.l10n.imagePaddingValuePx(value.toStringAsFixed(0)),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
            ),
          ],
        ),
        Slider(
          value: value,
          min: 0,
          max: max,
          divisions: max.toInt(),
          label: value.toStringAsFixed(0),
          onChanged: onChanged,
        ),
      ],
    );
  }
}
