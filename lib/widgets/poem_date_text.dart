import 'package:material_ui/material_ui.dart';

import '../database/database.dart';
import '../l10n/l10n_ext.dart';

class PoemDateText extends StatelessWidget {
  const PoemDateText({super.key, required this.model, this.includeTime = false, this.style, this.textAlign});

  final PoemModel model;
  final bool includeTime;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final date = model.createdAt ?? model.lastEdit;
    if (date == null) return const SizedBox.shrink();

    final formatter = context.dateFormatYMMMd(includeTime: includeTime);

    final defaultStyle = Theme.of(context).textTheme.labelMedium
        ?.copyWith(color: Theme.of(context).colorScheme.outline);

    return Text(formatter.format(date), textAlign: textAlign, style: style ?? defaultStyle);
  }
}
