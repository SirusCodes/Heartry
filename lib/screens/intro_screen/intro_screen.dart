import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:liquid_swipe/liquid_swipe.dart';
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../cubits/auth/auth_cubit.dart';
import '../../cubits/auth/auth_state.dart';
import '../../cubits/backup_settings/backup_settings_cubit.dart';
import '../../cubits/sync_engine/sync_engine_cubit.dart';
import '../../database/config.dart';
import '../../utils/app_logger.dart';
import '../../utils/initial_data_setup.dart';
import '../../utils/theme.dart';
import '../../utils/url_launcher_helper.dart';
import '../../widgets/constrained_width_container.dart';
import '../poems_screen/poems_screen.dart';
import '../sync_setup_screen/sync_setup_screen.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  static const String routePath = '/intro';

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  final TextEditingController _nameController = TextEditingController();
  bool _enableSlideIcon = true;
  bool _awaitingSignIn = false;
  bool _isSettingUpCloudSync = false;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _startGoogleSignIn() {
    _awaitingSignIn = true;
    context.read<AuthCubit>().signIn();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      const _WelcomePage(),
      const _ProfilePage(),
      _NamePage(nameController: _nameController, onContinueWithGoogle: _startGoogleSignIn),
    ];

    return PopScope(
      canPop: !_isSettingUpCloudSync,
      child: Scaffold(
        body: Theme(
          data: getLightTheme(heartryLightColorScheme),
          child: Consumer(
            builder: (context, ref, child) => BlocListener<AuthCubit, AuthState>(
              listener: (listenerContext, authState) => _onAuthChanged(listenerContext, authState, ref),
              child: child!,
            ),
            child: SafeArea(
              child: Stack(
                children: [
                  LiquidSwipe(
                    pages: pages,
                    enableLoop: false,
                    onPageChangeCallback: (activePageIndex) {
                      if (!mounted) return;
                      setState(() {
                        _enableSlideIcon = activePageIndex != pages.length - 1;
                      });
                    },
                    positionSlideIcon: .5,
                    ignoreUserGestureWhileAnimating: true,
                    slideIconWidget: _enableSlideIcon
                        ? const Icon(Icons.chevron_left_rounded, color: Colors.white, size: 40)
                        : null,
                  ),
                  if (_isSettingUpCloudSync)
                    Semantics(
                      liveRegion: true,
                      label: 'Setting up your device with Cloud Sync...',
                      child: ColoredBox(
                        color: Colors.black54,
                        child: Center(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircularProgressIndicator(color: heartryLightColorScheme.primary),
                                  const SizedBox(height: 16),
                                  const Text('Setting up your device with Cloud Sync...'),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onAuthChanged(BuildContext listenerContext, AuthState authState, WidgetRef ref) async {
    if (authState is AuthError) {
      _awaitingSignIn = false;
      ScaffoldMessenger.of(listenerContext)
          .showSnackBar(SnackBar(content: Text(authState.message), duration: const Duration(seconds: 4)));
      return;
    }

    if (authState is AuthUnauthenticated) {
      _awaitingSignIn = false;
      return;
    }

    if (authState is AuthAuthenticated && _awaitingSignIn) {
      _awaitingSignIn = false;
      final typedName = _nameController.text.trim();
      final configNotifier = ref.read(configProvider.notifier);
      if (typedName.isEmpty) {
        configNotifier.name = authState.user.displayName ?? "User";
      } else {
        configNotifier.name = typedName;
      }

      final backupSettingsCubit = listenerContext.read<BackupSettingsCubit>();
      await backupSettingsCubit.refresh();
      if (!listenerContext.mounted) return;

      if (backupSettingsCubit.state.settings.cloudSyncEnabled) {
        if (!mounted) return;
        setState(() => _isSettingUpCloudSync = true);
        try {
          await listenerContext.read<SyncEngineCubit>().setSyncEnabled(true);
        } catch (e, st) {
          AppLogger.instance.error('Initial cloud sync failed', error: e, stackTrace: st);
          if (!listenerContext.mounted) return;
          ScaffoldMessenger.of(listenerContext)
              .showSnackBar(SnackBar(content: Text('Initial sync failed: $e'), duration: const Duration(seconds: 4)));
        } finally {
          if (mounted) {
            setState(() => _isSettingUpCloudSync = false);
          }
        }
        if (!listenerContext.mounted) return;
        configNotifier.hasCompletedOnboarding = true;
        listenerContext.go(PoemScreen.routePath);
        return;
      }

      if (listenerContext.mounted) {
        listenerContext.go('${SyncSetupScreen.routePath}?onboarding=true');
      }
    }
  }
}

class _NamePage extends ConsumerStatefulWidget {
  const _NamePage({required this.nameController, required this.onContinueWithGoogle});

  final TextEditingController nameController;
  final VoidCallback onContinueWithGoogle;

  @override
  _NamePageState createState() => _NamePageState();
}

class _NamePageState extends ConsumerState<_NamePage> {
  TextEditingController get _nameController => widget.nameController;

  bool showingDialog = false;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.deepPurple.shade100,
      child: ConstrainedWidthContainer(
        maxWidth: 600,
        padding: const EdgeInsets.all(15.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Spacer(),
            const Text(
              "Write your name",
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 50,
                color: Colors.deepPurple,
                fontWeight: FontWeight.w600,
                fontFamily: "Caveat",
              ),
            ),
            const SizedBox(height: 35),
            TextFormField(
              autovalidateMode: AutovalidateMode.onUserInteraction,
              controller: _nameController,
              validator: (value) {
                if (value == null || value.isEmpty) return "Please enter your name";

                return null;
              },
              onSaved: (newValue) {
                ref.read(configProvider.notifier).name = newValue;
              },
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                hintText: "Your Name",
                labelText: "Name",
                border: const OutlineInputBorder(),
                suffixIcon: ValueListenableBuilder(
                  valueListenable: _nameController,
                  builder: (context, value, child) => IconButton(
                    color: Colors.deepPurple,
                    onPressed:
                        value
                            .text
                            .isNotEmpty //
                        ? _onNameFeildSubmitted
                        : null,
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ),
              ),
            ),
            const Spacer(),
            RichText(
              textAlign: TextAlign.center,
              text: TextSpan(
                style: TextStyle(color: Colors.deepPurple.shade400, fontSize: 10),
                children: <InlineSpan>[
                  const TextSpan(text: "By continuing you accept our "),
                  TextSpan(
                    text: "Privacy Statement",
                    style: TextStyle(color: Colors.deepPurple.shade700, fontWeight: FontWeight.bold),
                    recognizer: TapGestureRecognizer()
                      ..onTap = () {
                        context.safeLaunchURL("https://heartry.darshanrander.com/policy", name: "Privacy Statement");
                      },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 15),
            BlocBuilder<AuthCubit, AuthState>(
              builder: (context, authState) {
                final isLoading = authState is AuthLoading;
                return ElevatedButton(
                  onPressed: isLoading ? null : widget.onContinueWithGoogle,
                  child: isLoading
                      ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text("Continue with Google"),
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _onNameFeildSubmitted() async {
    await InitialDataSetup.addDetailsInDB(_nameController.text);
    final config = ref.read(configProvider.notifier);
    config.name = _nameController.text;
    config.hasCompletedOnboarding = true;

    if (mounted) {
      context.replace(PoemScreen.routePath);
    }
  }
}

class _ProfilePage extends ConsumerWidget {
  const _ProfilePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAndroid = Theme.of(context).platform == TargetPlatform.android;

    return Container(
      color: Colors.deepPurple.shade300,
      child: ConstrainedWidthContainer(
        maxWidth: 600,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Spacer(),
            const Text(
              "Let's update your profile...",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 50, color: Colors.white, fontWeight: FontWeight.w600, fontFamily: "Caveat"),
            ),
            const SizedBox(height: 45),
            Consumer(
              builder: (context, ref, child) {
                final imagePath = ref.watch(configProvider).whenOrNull(data: (data) => data.profile);
                return CircleAvatar(
                  maxRadius: 100,
                  minRadius: 80,
                  backgroundImage:
                      imagePath !=
                          null //
                      ? FileImage(File(imagePath))
                      : null,
                  child: isAndroid
                      ? FutureBuilder(
                          future: _retriveImage(ref, context),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.done) {
                              return imagePath == null ? const Icon(Icons.person, size: 100) : const SizedBox.shrink();
                            }
                            return const CircularProgressIndicator();
                          },
                        )
                      : imagePath == null
                      ? const Icon(Icons.person, size: 100)
                      : null,
                );
              },
            ),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(15.0),
              child: Column(
                children: <Widget>[
                  _buildDialogButton(
                    context,
                    onPressed: () => _updateImage(ref, context, ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    text: "Add from gallery",
                  ),
                  _buildDialogButton(
                    context,
                    onPressed: () => _updateImage(ref, context, ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    text: "Capture from camera",
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _retriveImage(WidgetRef ref, BuildContext context) async {
    final config = ref.read(configProvider.notifier);
    final retrievedImage = await ImagePicker().retrieveLostData();

    if (retrievedImage.isEmpty) return;

    final image = retrievedImage.file;
    if (image == null) return;

    config.profile = await _saveImageInAppStorage(image);
  }

  ElevatedButton _buildDialogButton(
    BuildContext context, {
    required VoidCallback onPressed,
    required Icon icon,
    required String text,
  }) {
    return ElevatedButton(
      onPressed: onPressed,
      child: Row(children: <Widget>[icon, const Spacer(), Text(text), const Spacer()]),
    );
  }

  Future<void> _updateImage(WidgetRef ref, BuildContext context, ImageSource source) async {
    final config = ref.read(configProvider.notifier);
    final picker = ImagePicker();
    final scaffoldMessenger = ScaffoldMessenger.of(context);

    try {
      final pickedImage = await picker.pickImage(source: source, requestFullMetadata: false);
      if (pickedImage == null) return;

      config.profile = await _saveImageInAppStorage(pickedImage);
    } on PlatformException {
      scaffoldMessenger.showSnackBar(
        const SnackBar(content: Text("Permission denied"), duration: Duration(seconds: 3)),
      );
    }
  }

  Future<String> _saveImageInAppStorage(XFile pickedImage) async {
    imageCache.clear();

    final directory = await getApplicationDocumentsDirectory();
    final file = p.basename(pickedImage.path);

    final imageSaved = p.join(directory.path, file);
    final image = await File(imageSaved).writeAsBytes(await pickedImage.readAsBytes());

    return image.path;
  }
}

class _WelcomePage extends StatelessWidget {
  const _WelcomePage();

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.deepPurple.shade500,
      child: ConstrainedWidthContainer(
        maxWidth: 600,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              "Welcome!",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 50, color: Colors.white, fontWeight: FontWeight.w600, fontFamily: "Caveat"),
            ),
            const SizedBox(height: 100),
            CircleAvatar(
              minRadius: 80,
              maxRadius: 100,
              backgroundColor: Colors.white,
              child: Image.asset("assets/launcher_icon.png"),
            ),
            const SizedBox(height: 50),
            const Text(
              "Heart + Poetry = Heartry",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 25, color: Colors.white, fontFamily: "Caveat"),
            ),
            const Text(
              "Swipe left to continue",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 20, color: Colors.white70, fontFamily: "Caveat"),
            ),
            const SizedBox(height: 50),
          ],
        ),
      ),
    );
  }
}
