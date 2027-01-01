import 'dart:async';
import 'dart:io';

import 'package:animations/animations.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:heartry/screens/poems_screen/providers/multi_select_provider.dart';
import 'package:heartry/utils/workmanager_helper.dart';
import 'package:go_router/go_router.dart';

import '../../cubits/auth/auth_cubit.dart';
import '../../cubits/auth/auth_state.dart';
import '../../cubits/backup_settings/backup_settings_cubit.dart';
import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../cubits/sync_engine/sync_engine_state.dart';
import '../../database/database.dart';
import '../../init_get_it.dart';
import '../../l10n/l10n_ext.dart';
import '../../utils/poem_utils.dart';
import '../../utils/app_logger.dart';

import 'package:url_launcher/url_launcher_string.dart';

import '../../utils/url_launcher_helper.dart';

import '../../database/config.dart';
import '../../providers/app_version_manager_provider.dart';
import '../../providers/changelog_provider.dart';
import '../../providers/list_grid_provider.dart';
import '../../providers/stream_poem_provider.dart';
import '../../utils/share_helper.dart';
import '../../widgets/share_option_list.dart';

import '../settings_screen/settings_screen.dart';
import '../profile_screen/profile_screen.dart';
import '../sync_screen/sync_conflicts_screen.dart';
import '../sync_setup_screen/sync_setup_screen.dart';
import '../../widgets/constrained_width_container.dart';
import '../reader_screen/reader_screen.dart';
import '../writing_screen/writing_screen.dart';
import 'widgets/poem_card.dart';

class PoemScreen extends ConsumerStatefulWidget {
  const PoemScreen({super.key});

  static const String routePath = '/poems';

  @override
  ConsumerState<PoemScreen> createState() => _PoemScreenState();
}

class _PoemScreenState extends ConsumerState<PoemScreen> {
  bool _pendingSyncPrompt = false;
  bool _isSyncPromptShowing = false;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await checkIfChangelog();
      if (!mounted) return;
      await _maybeShowSyncSetupPrompt();
    });
  }

  Future<void> requestNotifPerm() async {
    final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();

    final androidNotif = flutterLocalNotificationsPlugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

    await androidNotif?.requestNotificationsPermission();
  }

  Future<void> checkIfChangelog() async {
    final appVersionManager = ref.read(appVersionManagerProvider);
    final isUpdated = await appVersionManager.isAppUpdated();
    if (isUpdated) {
      await _showChangelogs();
      await requestNotifPerm();
    }
  }

  Future<void> _maybeShowSyncSetupPrompt() async {
    if (_isSyncPromptShowing) return;
    final authState = context.read<AuthCubit>().state;
    if (authState is AuthLoading || authState is AuthInitial) {
      _pendingSyncPrompt = true;
      return;
    }
    _pendingSyncPrompt = false;
    if (authState is! AuthUnauthenticated) return;

    _isSyncPromptShowing = true;
    final authCubit = context.read<AuthCubit>();
    final backupSettingsCubit = context.read<BackupSettingsCubit>();
    final syncEngineCubit = context.read<SyncEngineCubit>();
    final configNotifier = ref.read(configProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    var shouldEnableSync = false;
    var shouldNavigateToSetup = false;

    try {
      final config = await ref.read(configProvider.future);
      if (!mounted || config.hasSeenSyncSetupPrompt || ModalRoute.of(context)?.isCurrent != true) return;

      final didSignIn = await showModalBottomSheet<bool>(
        context: context,
        showDragHandle: true,
        builder: (sheetContext) => _SyncSetupPromptSheet(
          onContinueWithGoogle: () => unawaited(authCubit.signIn()),
          onNotNow: () => Navigator.of(sheetContext).pop(false),
        ),
      );
      if (didSignIn == true) {
        await backupSettingsCubit.refresh();
        shouldEnableSync = backupSettingsCubit.state.settings.cloudSyncEnabled;
        shouldNavigateToSetup = !shouldEnableSync;
      }
      configNotifier.hasSeenSyncSetupPrompt = true;
    } finally {
      _isSyncPromptShowing = false;
    }

    if (!mounted) return;
    if (shouldEnableSync) {
      try {
        await syncEngineCubit.setSyncEnabled(true);
      } catch (e, st) {
        AppLogger.instance.error('Failed to enable cloud sync', error: e, stackTrace: st);
        if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
        messenger.showSnackBar(SnackBar(content: Text(l10n.poemsEnableCloudSyncError(e.toString()))));
      }
    } else if (shouldNavigateToSetup && ModalRoute.of(context)?.isCurrent == true) {
      unawaited(context.push(SyncSetupScreen.routePath));
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, authState) {
        if (!_pendingSyncPrompt) return;
        if (authState is AuthUnauthenticated) {
          _pendingSyncPrompt = false;
          unawaited(_maybeShowSyncSetupPrompt());
        } else if (authState is! AuthLoading && authState is! AuthInitial) {
          _pendingSyncPrompt = false;
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: ConstrainedWidthContainer(
            maxWidth: 1000,
            child: NestedScrollView(
              floatHeaderSlivers: true,
              headerSliverBuilder: (_, _) => [const SliverToBoxAdapter(child: _CAppBar())],
              body: const _CBody(),
            ),
          ),
        ),
        floatingActionButton: OpenContainer(
          closedColor: Colors.transparent,
          closedElevation: 0,
          closedShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          openBuilder: (_, _) => const WritingScreen(),
          closedBuilder: (_, _) => AbsorbPointer(
            child: FloatingActionButton(onPressed: () {}, child: const Icon(Icons.add)),
          ),
        ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endContained,
        bottomNavigationBar: BottomAppBar(
          child: ConstrainedWidthContainer(
            maxWidth: 1000,
            child: Row(
              children: [
                IconButton(onPressed: () => context.push(SettingsScreen.routePath), icon: const Icon(Icons.settings)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _showChangelogs() async {
    return showDialog(
      context: context,
      builder: (_) => const Dialog(child: _ChangelogDialog()),
    );
  }
}

class _ChangelogDialog extends StatelessWidget {
  const _ChangelogDialog();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        children: [
          Expanded(
            child: Consumer(
              builder: (context, ref, child) {
                final changelog = ref.watch(changelogProvider);
                return changelog.when(
                  data: (value) {
                    final theme = Theme.of(context);
                    final colorScheme = theme.colorScheme;
                    final textTheme = theme.textTheme;
                    final onSurface = colorScheme.onSurface;
                    final markdownStyle = MarkdownStyleSheet(
                      p: textTheme.bodyMedium?.copyWith(color: onSurface),
                      h1: textTheme.headlineMedium?.copyWith(color: onSurface),
                      h2: textTheme.headlineSmall?.copyWith(color: onSurface),
                      h3: textTheme.titleLarge?.copyWith(color: onSurface),
                      h4: textTheme.titleMedium?.copyWith(color: onSurface),
                      h5: textTheme.titleSmall?.copyWith(color: onSurface),
                      h6: textTheme.labelLarge?.copyWith(color: onSurface),
                      em: TextStyle(fontStyle: FontStyle.italic, color: onSurface),
                      strong: TextStyle(fontWeight: FontWeight.bold, color: onSurface),
                      del: TextStyle(decoration: TextDecoration.lineThrough, color: onSurface),
                      listBullet: textTheme.bodyMedium?.copyWith(color: onSurface),
                      blockquote: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                      blockquoteDecoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      code: textTheme.bodySmall?.copyWith(
                        fontFamily: 'monospace',
                        color: onSurface,
                        backgroundColor: colorScheme.surfaceContainerHighest,
                      ),
                      codeblockDecoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      a: TextStyle(color: colorScheme.primary, decoration: TextDecoration.underline),
                      horizontalRuleDecoration: BoxDecoration(
                        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
                      ),
                    );
                    return Column(
                      children: [
                        Text(
                          context.l10n.poemsChangelogsTitle,
                          style: textTheme.headlineMedium?.copyWith(color: onSurface),
                        ),
                        const Divider(),
                        Expanded(
                          child: Markdown(data: value, styleSheet: markdownStyle),
                        ),
                      ],
                    );
                  },
                  error: (Object error, StackTrace stackTrace) => Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(context.l10n.poemsChangelogsFetchError),
                      ElevatedButton(
                        onPressed: () {
                          const githubChangelogUrl = "https://github.com/SirusCodes/Heartry/blob/main/CHANGELOG.md";
                          context.safeLaunchURL(githubChangelogUrl, name: context.l10n.poemsChangelogsTitle);
                        },
                        child: Text(context.l10n.poemsOpenChangelogsInBrowser),
                      ),
                    ],
                  ),
                  loading: () => const Center(child: CircularProgressIndicator()),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          OverflowBar(
            alignment: MainAxisAlignment.end,
            spacing: 8,
            overflowAlignment: OverflowBarAlignment.end,
            overflowSpacing: 8,
            children: [
              TextButton(onPressed: () => context.pop(), child: Text(context.l10n.poemsClose)),
              FilledButton(
                onPressed: () => context.safeLaunchURL(
                  "https://www.reddit.com/r/Heartry/",
                  name: "Reddit Community",
                  mode: LaunchMode.externalApplication,
                ),
                child: Text(context.l10n.poemsJoinRedditCommunity),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CAppBar extends ConsumerWidget {
  const _CAppBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showMultiOption = ref.watch(multiSelectEnabledProvider);

    return AnimatedCrossFade(
      firstChild: _DefaultAppBar(),
      secondChild: _Toolbar(),
      crossFadeState: showMultiOption ? CrossFadeState.showSecond : CrossFadeState.showFirst,
      duration: const Duration(milliseconds: 100),
    );
  }
}

class _DefaultAppBar extends ConsumerWidget {
  const _DefaultAppBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final imagePath =
        ref //
            .watch(configProvider)
            .whenOrNull(data: (data) => data.profile);
    final isGrid = ref.watch(listGridProvider);

    return Padding(
      padding: const EdgeInsets.only(top: 15.0, left: 15.0, right: 15.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onLongPress: () {
              throw Exception("Test crash");
            },
            child: Text(
              context.l10n.appTitle,
              style: Theme.of(context).textTheme.displaySmall!.copyWith(
                fontWeight: FontWeight.w600,
                fontFamily: "Caveat",
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          const Spacer(),

          BlocBuilder<SyncEngineCubit, SyncEngineState>(
            builder: (context, syncState) {
              if (syncState.conflictCount == 0) {
                return const SizedBox.shrink();
              }
              final colorScheme = Theme.of(context).colorScheme;
              return IconButton(
                tooltip: context.l10n.poemsSyncConflictsTooltip(syncState.conflictCount),
                onPressed: () => context.push(SyncConflictsScreen.routePath),
                icon: Badge.count(
                  count: syncState.conflictCount,
                  backgroundColor: colorScheme.error,
                  textColor: colorScheme.onError,
                  child: Icon(Icons.sync_problem_rounded, color: colorScheme.error),
                ),
              );
            },
          ),

          IconButton(
            onPressed: () {
              ref.read(listGridProvider.notifier).toggle();
            },
            icon: isGrid ? const Icon(Icons.list_alt_rounded) : const Icon(Icons.grid_view),
          ),
          _SearchIcon(isGrid: isGrid),

          const SizedBox(width: 10),
          GestureDetector(
            onTap: () => context.push(ProfileScreen.routePath),
            child: CircleAvatar(
              backgroundImage: imagePath != null ? FileImage(File(imagePath)) : null,
              child: imagePath == null ? const Icon(Icons.person) : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _Toolbar extends ConsumerWidget {
  const _Toolbar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPoems = ref.watch(selectedPoemsProvider);

    return Padding(
      padding: const EdgeInsets.only(top: 15.0, left: 5.0, right: 5.0),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            onPressed: () => ref.read(selectedPoemsProvider.notifier).clear(),
          ),
          Text(selectedPoems.length.toString(), style: Theme.of(context).textTheme.bodyLarge),
          const Spacer(),
          if (selectedPoems.length == 1) ...[
            IconButton(icon: const Icon(Icons.share), onPressed: () => _shareClicked(context, selectedPoems.first)),
            IconButton(
              icon: const Icon(Icons.remove_red_eye_rounded),
              onPressed: () => _navigateToReaderScreen(context, selectedPoems.first),
            ),
          ],
          IconButton(icon: const Icon(Icons.delete), onPressed: () => _moveToBin(context, selectedPoems, ref)),
        ],
      ),
    );
  }

  void _shareClicked(BuildContext context, PoemModel poem) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, child) {
          final poet =
              ref //
                  .watch(configProvider)
                  .whenOrNull(data: (data) => data.name);

          return ShareOptionList(
            onShareAsImage: () => ShareHelper.shareAsImage(
              context,
              title: poem.title,
              poem: poem.poemRich,
              poet: poet ?? context.l10n.poemsUnknownAuthor,
            ),
            onShareAsText: () => ShareHelper.shareAsText(
              title: poem.title,
              poem: poem.poemRich.toMarkdown(),
              poet: poet ?? context.l10n.poemsUnknownAuthor,
            ),
          );
        },
      ),
    );
  }

  void _navigateToReaderScreen(BuildContext context, PoemModel poem) {
    context.push(ReaderScreen.route(poem.id!), extra: poem);
  }

  Future<void> _moveToBin(BuildContext context, List<PoemModel> selectedPoems, WidgetRef ref) async {
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;

    final result = await locator<Database>().softDeletePoems(selectedPoems);

    final String msg = result == 0 ? l10n.poemsMoveToBinFailed : l10n.poemsMovedToBin;

    registerDeleteBinWorkmanager();

    scaffoldMessenger.showSnackBar(
      SnackBar(
        content: Text(msg),
        duration: Duration(seconds: result == 0 ? 5 : 2),
      ),
    );

    ref.read(selectedPoemsProvider.notifier).clear();
  }
}

class _SearchIcon extends StatelessWidget {
  const _SearchIcon({required this.isGrid});

  final bool isGrid;

  @override
  Widget build(BuildContext context) {
    return SearchAnchor(
      isFullScreen: true,
      builder: (context, controller) {
        return IconButton(
          onPressed: () {
            controller.openView();
          },
          icon: Icon(Icons.search),
        );
      },
      suggestionsBuilder: (context, controller) async {
        final query = controller.text;
        if (query.isEmpty) return [];

        final poems = await locator<Database>().searchPoems(query);

        return poems.map(
          (poem) => PoemCard(
            model: poem,
            onPressed: () {
              controller.closeView(null);
              context.push(WritingScreen.route(poem.id), extra: poem);
            },
          ),
        );
      },
      viewBuilder: (suggestions) => _PoemsLayout(
        isGrid: isGrid,
        itemBuilder: (context, index) {
          final poems = suggestions.toList();

          return Padding(
            padding: !isGrid ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5) : EdgeInsets.zero,
            child: poems[index],
          );
        },
        itemCount: suggestions.length,
      ),
    );
  }
}

class _CBody extends ConsumerWidget {
  const _CBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isGrid = ref.watch(listGridProvider);
    final poems = ref.watch(streamPoemProvider);
    final selectedPoems = ref.watch(selectedPoemsProvider);
    final multiSelectedEnabled = ref.watch(multiSelectEnabledProvider);

    return poems.when(
      data: (poems) {
        if (poems.isEmpty) {
          return InkWell(
            onTap: () => context.push(WritingScreen.routePath),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text("🥺", style: TextStyle(fontSize: 100)),
                const SizedBox(height: 10),
                Text(
                  context.l10n.poemsEmptyState,
                  style: Theme.of(context).textTheme.headlineMedium,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        }
        return _PoemsLayout(
          isGrid: isGrid,
          itemCount: poems.length,
          itemBuilder: (context, index) {
            final poem = poems[index];
            final isSelected = selectedPoems.indexWhere((t) => t.id == poem.id) != -1;

            return Padding(
              padding: !isGrid ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5) : EdgeInsets.zero,
              child: PoemCard(
                model: poem,
                isSelected: isSelected,
                key: ValueKey("${poem.lastEdit}-${poem.id}"),
                onPressed: () {
                  if (multiSelectedEnabled) {
                    ref.read(selectedPoemsProvider.notifier).toggle(poem);
                    return;
                  }
                  context.push(WritingScreen.route(poem.id), extra: poem);
                },
                onLongPress: () {
                  ref.read(selectedPoemsProvider.notifier).toggle(poem);
                },
              ),
            );
          },
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, st) => Center(child: Text(e.toString() + st.toString())),
    );
  }
}

class _PoemsLayout extends StatelessWidget {
  const _PoemsLayout({required this.isGrid, required this.itemBuilder, required this.itemCount});
  final bool isGrid;
  final IndexedWidgetBuilder itemBuilder;
  final int itemCount;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (isGrid) {
          final int columns = (constraints.maxWidth / 180).floor().clamp(2, 6);
          return MasonryGridView.count(
            crossAxisCount: columns,
            crossAxisSpacing: 10,
            padding: const EdgeInsets.all(10.0),
            mainAxisSpacing: 10,
            itemBuilder: itemBuilder,
            itemCount: itemCount,
          );
        } else {
          return ConstrainedWidthContainer(
            child: ListView.builder(itemCount: itemCount, itemBuilder: itemBuilder),
          );
        }
      },
    );
  }
}

class _SyncSetupPromptSheet extends StatelessWidget {
  const _SyncSetupPromptSheet({required this.onContinueWithGoogle, required this.onNotNow});

  final VoidCallback onContinueWithGoogle;
  final VoidCallback onNotNow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return BlocConsumer<AuthCubit, AuthState>(
      listener: (context, authState) {
        if (authState is AuthAuthenticated && Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      },
      builder: (context, authState) {
        final isLoading = authState is AuthLoading;
        final errorMessage = authState is AuthError ? authState.message : null;

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Icon(Icons.cloud_sync_outlined, size: 48, color: colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  context.l10n.poemsSyncPromptTitle,
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  context.l10n.poemsSyncPromptDescription,
                  style: theme.textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    errorMessage,
                    style: theme.textTheme.bodySmall?.copyWith(color: colorScheme.error),
                    textAlign: TextAlign.center,
                  ),
                ],
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: isLoading ? null : onContinueWithGoogle,
                  child: isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(context.l10n.poemsContinueWithGoogle),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: isLoading ? null : onNotNow, child: Text(context.l10n.poemsNotNow)),
              ],
            ),
          ),
        );
      },
    );
  }
}
