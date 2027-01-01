import '../database/database.dart';
import '../init_get_it.dart';
import '../l10n/app_localizations.dart';
import 'poem_utils.dart';

class InitialDataSetup {
  static Future<void> addDetailsInDB(String name, AppLocalizations l10n) async {
    final db = locator<Database>();
    final poemText = l10n.welcomePoemBody(name);
    final poemDelta = stringToDelta(poemText);

    await db.insertPoem(
      PoemModel(
        title: l10n.welcomePoemTitle,
        poem: poemText,
        poemRich: poemDelta,
        serverVersion: 0,
        isDirty: true,
        isHardDeleted: false,
      ),
    );
  }
}
