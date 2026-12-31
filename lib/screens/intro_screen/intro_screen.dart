import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../sync_setup_screen/sync_setup_screen.dart';
import 'widgets/intro_illustrations.dart';

class IntroScreen extends StatefulWidget {
  const IntroScreen({super.key});

  static const String routePath = '/intro';

  @override
  State<IntroScreen> createState() => _IntroScreenState();
}

class _IntroScreenState extends State<IntroScreen> {
  static const int _pageCount = 3;

  final PageController _pageController = PageController();
  int _currentPage = 0;

  bool get _isLastPage => _currentPage == _pageCount - 1;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToAccountSetup() {
    context.go('${SyncSetupScreen.routePath}?onboarding=true');
  }

  void _nextPage() {
    if (_isLastPage) {
      _goToAccountSetup();
      return;
    }
    _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  void _previousPage() {
    if (_currentPage == 0) return;
    _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Align(
                alignment: Alignment.centerRight,
                child: Visibility(
                  visible: !_isLastPage,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: TextButton(onPressed: _goToAccountSetup, child: const Text('Skip')),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _pageController,
                onPageChanged: (index) {
                  if (!mounted) return;
                  setState(() => _currentPage = index);
                },
                children: const [
                  _WelcomeSlide(),
                  _FeatureGroupSlide(
                    illustration: WriteAndShareIllustration(),
                    title: 'Write & Share Beautifully',
                    features: [
                      _FeatureItem(
                        icon: Icons.edit_note_rounded,
                        title: 'Distraction-free writing',
                        description: 'A clean editor with auto-save so no line is ever lost.',
                      ),
                      _FeatureItem(
                        icon: Icons.menu_book_rounded,
                        title: 'Reader Mode',
                        description: 'Read your poems peacefully without keyboard clutter.',
                      ),
                      _FeatureItem(
                        icon: Icons.auto_awesome_outlined,
                        title: 'Poem images & templates',
                        description: 'Turn poems into shareable images with custom fonts, gradients, and frames.',
                      ),
                    ],
                  ),
                  _FeatureGroupSlide(
                    illustration: SyncAndBackupIllustration(),
                    title: 'Always Safe & In Sync',
                    features: [
                      _FeatureItem(
                        icon: Icons.cloud_sync_outlined,
                        title: 'Heartry Cloud Sync',
                        description: 'Keep poems, templates, and settings synced across your devices.',
                      ),
                      _FeatureItem(
                        icon: Icons.add_to_drive_outlined,
                        title: 'Google Drive backups',
                        description: 'Automatic snapshots to your own Google Drive, ready to restore anytime.',
                      ),
                      _FeatureItem(
                        icon: Icons.lock_outline_rounded,
                        title: 'Offline-first & private',
                        description: 'Works without an account; you choose what leaves your device.',
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 84,
                    child: Visibility(
                      visible: _currentPage > 0,
                      maintainSize: true,
                      maintainAnimation: true,
                      maintainState: true,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(onPressed: _previousPage, child: const Text('Back')),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_pageCount, (index) {
                        final isActive = index == _currentPage;
                        return AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          margin: const EdgeInsets.symmetric(horizontal: 4),
                          height: 8,
                          width: isActive ? 24 : 8,
                          decoration: BoxDecoration(
                            color: isActive ? colorScheme.primary : colorScheme.outlineVariant,
                            borderRadius: BorderRadius.circular(8),
                          ),
                        );
                      }),
                    ),
                  ),
                  SizedBox(
                    width: 124,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FilledButton(onPressed: _nextPage, child: Text(_isLastPage ? 'Get Started' : 'Next')),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WelcomeSlide extends StatelessWidget {
  const _WelcomeSlide();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 168,
                height: 168,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.shadow.withValues(alpha: 0.1),
                      blurRadius: 20,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Image.asset('assets/launcher_icon.png', fit: BoxFit.contain),
              ),
              const SizedBox(height: 36),
              Text(
                'Welcome!',
                textAlign: TextAlign.center,
                style: textTheme.displaySmall?.copyWith(
                  fontFamily: 'Caveat',
                  fontSize: 52,
                  fontWeight: FontWeight.w600,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Heart + Poetry = Heartry',
                textAlign: TextAlign.center,
                style: textTheme.titleLarge?.copyWith(fontFamily: 'Caveat', fontSize: 28, color: colorScheme.onSurface),
              ),
              const SizedBox(height: 16),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'A calm space to write, design, and keep your poems safe.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyLarge?.copyWith(color: colorScheme.onSurfaceVariant),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeatureItem {
  const _FeatureItem({required this.icon, required this.title, required this.description});

  final IconData icon;
  final String title;
  final String description;
}

class _FeatureGroupSlide extends StatelessWidget {
  const _FeatureGroupSlide({required this.illustration, required this.title, required this.features});

  final Widget illustration;
  final String title;
  final List<_FeatureItem> features;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: illustration),
              const SizedBox(height: 28),
              Text(
                title,
                textAlign: TextAlign.center,
                style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: colorScheme.onSurface),
              ),
              const SizedBox(height: 20),
              ...features.map(
                (feature) => Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: colorScheme.secondaryContainer,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(feature.icon, size: 22, color: colorScheme.onSecondaryContainer),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              feature.title,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              feature.description,
                              style: textTheme.bodyMedium?.copyWith(color: colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
