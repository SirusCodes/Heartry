import 'package:material_ui/material_ui.dart';

class WriteAndShareIllustration extends StatelessWidget {
  const WriteAndShareIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 240,
      height: 210,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.primaryContainer.withValues(alpha: 0.45),
            ),
          ),
          // Back notebook/editor card
          Positioned(
            left: 24,
            top: 38,
            child: Transform.rotate(
              angle: -0.1,
              child: Container(
                width: 112,
                height: 132,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.shadow.withValues(alpha: 0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 8,
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final width in [78.0, 64.0, 72.0, 54.0, 68.0]) ...[
                      Container(
                        width: width,
                        height: 6,
                        decoration: BoxDecoration(
                          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.28),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
          ),
          // Overlapping shareable poem image card
          Positioned(
            right: 22,
            bottom: 24,
            child: Transform.rotate(
              angle: 0.1,
              child: Container(
                width: 108,
                height: 126,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: colorScheme.shadow.withValues(alpha: 0.12),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [colorScheme.primaryContainer, colorScheme.tertiaryContainer],
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_awesome_rounded, color: colorScheme.onPrimaryContainer, size: 28),
                      const SizedBox(height: 10),
                      Container(
                        width: 46,
                        height: 5,
                        decoration: BoxDecoration(
                          color: colorScheme.onPrimaryContainer.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        width: 32,
                        height: 5,
                        decoration: BoxDecoration(
                          color: colorScheme.onPrimaryContainer.withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // Floating pen badge
          Positioned(
            top: 22,
            right: 36,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: colorScheme.primary,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.primary.withValues(alpha: 0.35),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(Icons.edit_rounded, color: colorScheme.onPrimary, size: 22),
            ),
          ),
          // Small decorative sparkle
          Positioned(bottom: 30, left: 34, child: Icon(Icons.auto_awesome, color: colorScheme.tertiary, size: 20)),
        ],
      ),
    );
  }
}

class SyncAndBackupIllustration extends StatelessWidget {
  const SyncAndBackupIllustration({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return SizedBox(
      width: 240,
      height: 210,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 176,
            height: 176,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: colorScheme.primaryContainer.withValues(alpha: 0.45),
            ),
          ),
          // Subtle connecting line between devices
          Positioned(
            bottom: 62,
            child: Container(
              width: 120,
              height: 3,
              decoration: BoxDecoration(
                color: colorScheme.primary.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          // Left device (tablet)
          Positioned(
            left: 22,
            bottom: 28,
            child: Container(
              width: 82,
              height: 98,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withValues(alpha: 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final width in [46.0, 56.0, 40.0, 50.0]) ...[
                    Container(
                      width: width,
                      height: 5,
                      decoration: BoxDecoration(
                        color: colorScheme.onSurfaceVariant.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                ],
              ),
            ),
          ),
          // Right device (phone)
          Positioned(
            right: 26,
            bottom: 26,
            child: Container(
              width: 64,
              height: 92,
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withValues(alpha: 0.1),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final width in [34.0, 42.0, 28.0]) ...[
                    Container(
                      width: width,
                      height: 5,
                      decoration: BoxDecoration(
                        color: colorScheme.primary.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 7),
                  ],
                ],
              ),
            ),
          ),
          // Elevated center cloud sync emblem
          Positioned(
            top: 22,
            child: Container(
              width: 108,
              height: 74,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(36),
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withValues(alpha: 0.1),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Icon(Icons.cloud_sync_rounded, color: colorScheme.primary, size: 42),
            ),
          ),
          // Shield / backup badge
          Positioned(
            right: 16,
            top: 72,
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: colorScheme.tertiaryContainer,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: colorScheme.shadow.withValues(alpha: 0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Icon(Icons.verified_user_rounded, color: colorScheme.onTertiaryContainer, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}
