import 'package:material_ui/material_ui.dart';

import '../l10n/l10n_ext.dart';

class ShareOptionList extends StatelessWidget {
  const ShareOptionList({super.key, required this.onShareAsImage, required this.onShareAsText});

  final VoidCallback onShareAsImage, onShareAsText;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ListView(
      shrinkWrap: true,
      children: [
        const SizedBox(height: 8),
        ListTile(
          title: Text(l10n.commonShareAsText),
          trailing: const Icon(Icons.text_fields),
          onTap: () => onShareAsText.call(),
        ),
        ListTile(
          title: Text(l10n.commonShareAsImage),
          trailing: const Icon(Icons.image),
          onTap: () => onShareAsImage.call(),
        ),
      ],
    );
  }
}
