import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../l10n/l10n_ext.dart';

class OnlyBackButtonBottomAppBar extends StatelessWidget {
  const OnlyBackButtonBottomAppBar({super.key});

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      shape: AutomaticNotchedShape(
        const RoundedRectangleBorder(),
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
      ),
      child: Row(
        children: <Widget>[
          IconButton(
            tooltip: context.l10n.commonBack,
            icon: const Icon(Icons.arrow_back_ios),
            onPressed: () {
              context.pop();
            },
          ),
        ],
      ),
    );
  }
}
