import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons/lucide_icons.dart';

import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_icon_size.dart';
import '../../data/catch_box_item.dart';
import '../../data/catch_box_providers.dart';

/// 보관함에 든 사진. 파일을 찾는 동안이나 찾지 못하면 빈 자리만 보여 준다.
class CatchBoxPhoto extends ConsumerStatefulWidget {
  const CatchBoxPhoto({
    super.key,
    required this.item,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
  });

  final CatchBoxItem item;
  final BoxFit fit;
  final double? width;
  final double? height;

  @override
  ConsumerState<CatchBoxPhoto> createState() => _CatchBoxPhotoState();
}

class _CatchBoxPhotoState extends ConsumerState<CatchBoxPhoto> {
  late Future<File> _file;

  @override
  void initState() {
    super.initState();
    _file = ref.read(catchBoxStoreProvider).photoOf(widget.item);
  }

  @override
  void didUpdateWidget(CatchBoxPhoto old) {
    super.didUpdateWidget(old);
    if (old.item.photoFile != widget.item.photoFile) {
      _file = ref.read(catchBoxStoreProvider).photoOf(widget.item);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<File>(
      future: _file,
      builder: (context, snap) {
        final file = snap.data;
        if (file == null) return _empty(context);
        return Image.file(
          file,
          fit: widget.fit,
          width: widget.width,
          height: widget.height,
          errorBuilder: (context, _, __) => _empty(context),
        );
      },
    );
  }

  Widget _empty(BuildContext context) => Container(
        width: widget.width,
        height: widget.height,
        color: context.isDark ? AppColors.surface2 : AppColors.lightDivider,
        alignment: Alignment.center,
        child: Icon(LucideIcons.image,
            size: AppIconSize.md,
            color: context.isDark
                ? AppColors.textSecondary
                : AppColors.lightTextSub),
      );
}
