import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:go_router/go_router.dart';

import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../cubits/sync_engine/sync_engine_state.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/constrained_width_container.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../profile_screen/profile_screen.dart';
import '../personalize_theme/personalize_theme.dart';
import '../bin_screen/bin_screen.dart';
import '../about_screen/about_screen.dart';
import '../sync_screen/sync_screen_helpers.dart';
import '../sync_screen/sync_settings_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const String routePath = '/settings';

  @override
  Widget build(BuildContext context) {
    final isIOS = Theme.of(context).platform == TargetPlatform.iOS;

    return Scaffold(
      body: SafeArea(
        child: ConstrainedWidthContainer(
          child: ListView(
            children: [
              const CScreenTitle(title: "Settings"),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.person)),
                title: const Text("Profile"),
                subtitle: const Text("Name and picture"),
                onTap: () => context.push(ProfileScreen.routePath),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.palette)),
                title: const Text("Personalize"),
                subtitle: const Text("Theme and defaults"),
                onTap: () => context.push(PersonalizeScreen.routePath),
              ),
              BlocBuilder<SyncEngineCubit, SyncEngineState>(
                builder: (context, syncState) {
                  return ListTile(
                    leading: const CircleAvatar(child: Icon(Icons.cloud_sync)),
                    title: const Text("Backup & Sync"),
                    subtitle: Text(
                      syncState.conflictCount > 0
                          ? "${formatConflictCount(syncState.conflictCount)} to resolve"
                          : "Cloud sync and Google Drive backup",
                    ),
                    trailing: syncState.conflictCount > 0 ? Badge.count(count: syncState.conflictCount) : null,
                    onTap: () => context.push(SyncSettingsScreen.routePath),
                  );
                },
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Symbols.delete_rounded)),
                title: const Text("Bin"),
                subtitle: const Text("Restore from bin or delete permanently"),
                onTap: () => context.push(BinScreen.routePath),
              ),
              ListTile(
                leading: const CircleAvatar(child: Icon(Icons.info)),
                title: const Text("About"),
                subtitle: const Text("App info and development"),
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
