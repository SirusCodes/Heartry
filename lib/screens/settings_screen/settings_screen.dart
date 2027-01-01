import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:go_router/go_router.dart';

import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../cubits/sync_engine/sync_engine_state.dart';
import '../../l10n/l10n_ext.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../profile_screen/profile_screen.dart';
import '../personalize_theme/personalize_theme.dart';
import '../bin_screen/bin_screen.dart';
import '../about_screen/about_screen.dart';
import '../sync_screen/sync_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const String routePath = '/settings';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      body: SafeArea(
        child: ConstrainedWidthContainer(
          child: ListView(
            children: [
              CScreenTitle(title: l10n.settingsTitle),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: Text(l10n.settingsProfileTitle),
                subtitle: Text(l10n.settingsProfileSubtitle),
                onTap: () => context.push(ProfileScreen.routePath),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.palette)),
                title: Text(l10n.settingsPersonalizeTitle),
                subtitle: Text(l10n.settingsPersonalizeSubtitle),
                onTap: () => context.push(PersonalizeScreen.routePath),
              ),
              // TODO: Add a top-level Language setting here once more languages are added.
              BlocBuilder<SyncEngineCubit, SyncEngineState>(
                builder: (context, syncState) {
                  return ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.cloud_sync)),
                    title: Text(l10n.settingsBackupSyncTitle),
                    subtitle: Text(
                      syncState.conflictCount > 0
                          ? l10n.conflictsToResolve(syncState.conflictCount)
                          : l10n.settingsBackupSyncSubtitle,
                    ),
                    trailing: syncState.conflictCount > 0 ? Badge.count(count: syncState.conflictCount) : null,
                    onTap: () => context.push(SyncSettingsScreen.routePath),
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Symbols.delete_rounded)),
                title: Text(l10n.settingsBinTitle),
                subtitle: Text(l10n.settingsBinSubtitle),
                onTap: () => context.push(BinScreen.routePath),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.info)),
                title: Text(l10n.settingsAboutTitle),
                subtitle: Text(l10n.settingsAboutSubtitle),
                onTap: () => context.push(AboutScreen.routePath),
              ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: isIOS ? const OnlyBackButtonBottomAppBar() : null,
    );
  }
}
