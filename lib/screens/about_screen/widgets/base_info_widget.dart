import 'package:material_ui/material_ui.dart';

class BaseInfoWidget extends StatelessWidget {
  const BaseInfoWidget({super.key, required this.children, required this.title});

  final List<Widget> children;
  final String title;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.fromLTRB(15, 0, 15, 15),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.secondary),
        borderRadius: BorderRadius.circular(15),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 15.0, start: 15.0),
              child: Text(
                title,
                style: theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.secondary),
                textAlign: TextAlign.start,
              ),
            ),
            const SizedBox(height: 10),
            ...children,
          ],
        ),
      ),
    );
  }
}
