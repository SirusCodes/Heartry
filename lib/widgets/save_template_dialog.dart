import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../database/database.dart';
import '../image_builder/core/image_layer.dart';
import '../init_get_it.dart';
import '../l10n/l10n_ext.dart';

class SaveTemplateDialog extends StatefulWidget {
  final ImageLayer rootLayer;
  final VoidCallback onSaved;

  const SaveTemplateDialog({super.key, required this.rootLayer, required this.onSaved});

  @override
  State<SaveTemplateDialog> createState() => _SaveTemplateDialogState();
}

class _SaveTemplateDialogState extends State<SaveTemplateDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.commonSaveCustomTemplateTitle),
      content: TextField(
        controller: _controller,
        decoration: InputDecoration(labelText: l10n.commonTemplateNameLabel, hintText: l10n.commonTemplateNameHint),
        autofocus: true,
      ),
      actions: [
        TextButton(onPressed: () => context.pop(), child: Text(l10n.commonCancel)),
        TextButton(
          onPressed: () async {
            final name = _controller.text.trim();
            if (name.isNotEmpty) {
              final serialized = widget.rootLayer.toJson();
              if (serialized != null) {
                await locator<Database>().insertTemplate(
                  TemplateModel(
                    name: name,
                    data: json.encode(serialized),
                    isDefault: false,
                    serverVersion: 0,
                    isDirty: true,
                  ),
                );

                widget.onSaved();

                if (context.mounted) {
                  context.pop();
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.commonTemplateSaved(name))));
                }
              }
            }
          },
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
