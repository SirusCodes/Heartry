import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heartry/image_builder/core/text_spliting_service.dart';
import 'package:heartry/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

import 'helpers/l10n_test_wrapper.dart';

void main() {
  testWidgets('TextSplittingService uses the provided textStyle for layout calculations', (tester) async {
    late List<Delta> compactPages;
    late List<Delta> tallPages;
    late List<Delta> fontOnlyPages;

    final poem = Delta()..insert(List.filled(6, 'Hello world').join('\n'));

    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: testLocalizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Builder(
          builder: (context) {
            final compactService = TextSplittingService(
              context: context,
              constraints: const BoxConstraints(maxWidth: 300, maxHeight: 300),
              title: 'Title',
              poet: 'Poet',
              poem: poem,
              contentPadding: const EdgeInsets.all(16),
              textStyle: const TextStyle(fontFamily: 'Caveat', height: 1.0),
            );
            compactPages = compactService.getPoemSeparated(1.0);

            final tallService = TextSplittingService(
              context: context,
              constraints: const BoxConstraints(maxWidth: 300, maxHeight: 300),
              title: 'Title',
              poet: 'Poet',
              poem: poem,
              contentPadding: const EdgeInsets.all(16),
              textStyle: const TextStyle(fontFamily: 'Caveat', height: 4.0),
            );
            tallPages = tallService.getPoemSeparated(1.0);

            final fontOnlyService = TextSplittingService(
              context: context,
              constraints: const BoxConstraints(maxWidth: 300, maxHeight: 300),
              title: 'Title',
              poet: 'Poet',
              poem: poem,
              contentPadding: const EdgeInsets.all(16),
              textStyle: const TextStyle(fontFamily: 'Lato'),
            );
            fontOnlyPages = fontOnlyService.getPoemSeparated(1.0);

            return const SizedBox.shrink();
          },
        ),
      ),
    );

    expect(compactPages, isNotEmpty);
    expect(fontOnlyPages, isNotEmpty);
    expect(tallPages.length, greaterThan(compactPages.length));
  });
}
