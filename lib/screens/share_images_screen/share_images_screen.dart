import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../l10n/l10n_ext.dart';
import '../../widgets/c_screen_title.dart';
import '../../widgets/only_back_button_bottom_app_bar.dart';
import '../../utils/app_logger.dart';

class ShareImagesScreen extends StatelessWidget {
  const ShareImagesScreen({super.key, required this.images});

  static const String routePath = '/share-images';

  final List<String> images;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(child: CScreenTitle(title: l10n.shareImagesTitle)),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(15, 0, 15, 15),
              sliver: SliverGrid.count(
                crossAxisCount: 2,
                childAspectRatio: 9 / 16,
                crossAxisSpacing: 15,
                mainAxisSpacing: 15,
                children: images
                    .map(
                      (path) => InkWell(
                        onTap: () async {
                          try {
                            await SharePlus.instance.share(ShareParams(files: [XFile(path, mimeType: "image/png")]));
                          } catch (e, st) {
                            AppLogger.instance.error('Failed to share image', error: e, stackTrace: st);
                            if (context.mounted) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(SnackBar(content: Text(l10n.imageShareFailed(e.toString()))));
                            }

                            rethrow;
                          }
                        },
                        child: Card(child: Image.file(File(path))),
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Platform.isIOS ? const OnlyBackButtonBottomAppBar() : null,
    );
  }
}
