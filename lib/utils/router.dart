import 'package:material_ui/material_ui.dart';
import 'package:flutter_quill/quill_delta.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../database/config.dart';
import '../database/database.dart';
import '../screens/about_screen/about_screen.dart';
import '../screens/bin_screen/bin_screen.dart';
import '../screens/image_screen/custom_template_creator.dart';
import '../screens/image_screen/image_screen.dart';
import '../screens/intro_screen/intro_screen.dart';
import '../screens/personalize_theme/personalize_theme.dart';
import '../screens/poems_screen/poems_screen.dart';
import '../screens/profile_screen/profile_screen.dart';
import '../screens/reader_screen/reader_screen.dart';
import '../screens/restore_screen/restore_backups_screen.dart';
import '../screens/restore_screen/restore_preview_screen.dart';
import '../screens/restore_screen/restore_screen.dart';
import '../screens/settings_screen/settings_screen.dart';
import '../screens/share_images_screen/share_images_screen.dart';
import '../screens/sync_screen/account_switch_details_screen.dart';
import '../screens/sync_screen/sync_conflict_detail_screen.dart';
import '../screens/sync_screen/sync_conflicts_screen.dart';
import '../screens/sync_screen/sync_settings_screen.dart';
import '../screens/sync_setup_screen/sync_setup_screen.dart';
import '../screens/writing_screen/writing_screen.dart';

class RootInitialScreen extends ConsumerWidget {
  const RootInitialScreen({super.key});

  static const String routePath = '/';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final configAsync = ref.watch(configProvider);
    return configAsync.when(
      data: (config) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted) return;
          if (config.hasCompletedOnboarding) {
            context.go(PoemScreen.routePath);
          } else {
            context.go(IntroScreen.routePath);
          }
        });
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      },
      error: (err, st) => Scaffold(body: Center(child: Text("$err"))),
      loading: () => const Scaffold(body: Center(child: CircularProgressIndicator())),
    );
  }
}

final GoRouter goRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: RootInitialScreen.routePath, builder: (context, state) => const RootInitialScreen()),
    GoRoute(path: IntroScreen.routePath, builder: (context, state) => const IntroScreen()),
    GoRoute(path: RestoreScreen.routePath, builder: (context, state) => const RestoreScreen()),
    GoRoute(path: RestoreBackupsScreen.routePath, builder: (context, state) => const RestoreBackupsScreen()),
    GoRoute(path: RestorePreviewScreen.routePath, builder: (context, state) => const RestorePreviewScreen()),
    GoRoute(path: PoemScreen.routePath, builder: (context, state) => const PoemScreen()),
    GoRoute(path: WritingScreen.routePath, builder: (context, state) => const WritingScreen()),
    GoRoute(
      path: WritingScreen.routePathWithId,
      builder: (context, state) {
        final idStr = state.pathParameters['id'];
        final id = idStr != null ? int.tryParse(idStr) : null;
        final extraModel = state.extra is PoemModel ? state.extra as PoemModel : null;
        return WritingScreen(model: extraModel, poemId: id);
      },
    ),
    GoRoute(
      path: ReaderScreen.routePath,
      builder: (context, state) {
        final idStr = state.pathParameters['id'];
        final id = idStr != null ? int.tryParse(idStr) : null;
        final extraModel = state.extra is PoemModel ? state.extra as PoemModel : null;
        final isFromBin = state.uri.queryParameters['bin'] == 'true';
        return ReaderScreen(model: extraModel, poemId: id, isFromBin: isFromBin);
      },
    ),
    GoRoute(
      path: ImageScreen.routePath,
      redirect: (context, state) {
        final extra = state.extra;
        if (extra is! Map<String, dynamic> || extra['poem'] is! Delta) {
          return PoemScreen.routePath;
        }
        return null;
      },
      builder: (context, state) {
        final params = state.extra! as Map<String, dynamic>;
        return ImageScreen(
          title: params['title'] as String?,
          poet: params['poet'] as String?,
          poem: params['poem'] as Delta,
        );
      },
    ),
    GoRoute(path: CustomTemplateCreator.routePath, builder: (context, state) => const CustomTemplateCreator()),
    GoRoute(
      path: ShareImagesScreen.routePath,
      redirect: (context, state) {
        if (state.extra is! List<String>) {
          return PoemScreen.routePath;
        }
        return null;
      },
      builder: (context, state) {
        final images = state.extra! as List<String>;
        return ShareImagesScreen(images: images);
      },
    ),
    GoRoute(path: SettingsScreen.routePath, builder: (context, state) => const SettingsScreen()),
    GoRoute(path: ProfileScreen.routePath, builder: (context, state) => const ProfileScreen()),
    GoRoute(path: PersonalizeScreen.routePath, builder: (context, state) => const PersonalizeScreen()),
    GoRoute(path: '/backup', redirect: (context, state) => SyncSettingsScreen.routePath),
    GoRoute(path: SyncSettingsScreen.routePath, builder: (context, state) => const SyncSettingsScreen()),
    GoRoute(
      path: SyncSetupScreen.routePath,
      builder: (context, state) => SyncSetupScreen(
        isOnboarding: state.uri.queryParameters['onboarding'] == 'true',
        defaultCloudSyncOn: state.uri.queryParameters['defaultCloudSyncOn'] == 'true',
      ),
    ),
    GoRoute(
      path: AccountSwitchDetailsScreen.routePath,
      builder: (context, state) {
        final args = state.extra is AccountSwitchDetailsArgs
            ? state.extra! as AccountSwitchDetailsArgs
            : const AccountSwitchDetailsArgs(poemTitles: [], templateTitles: []);
        return AccountSwitchDetailsScreen(poemTitles: args.poemTitles, templateTitles: args.templateTitles);
      },
    ),
    GoRoute(path: SyncConflictsScreen.routePath, builder: (context, state) => const SyncConflictsScreen()),
    GoRoute(
      path: SyncConflictDetailScreen.routePath,
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['id'] ?? '') ?? 0;
        final extra = state.extra is SyncConflictModel ? state.extra as SyncConflictModel : null;
        return SyncConflictDetailScreen(conflictId: id, conflict: extra);
      },
    ),
    GoRoute(path: BinScreen.routePath, builder: (context, state) => const BinScreen()),
    GoRoute(path: AboutScreen.routePath, builder: (context, state) => const AboutScreen()),
  ],
);
