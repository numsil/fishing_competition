import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons/lucide_icons.dart';
import '../../../../core/extensions/theme_extensions.dart';
import '../../../../core/widgets/app_button.dart';
import '../../../../core/widgets/app_snack_bar.dart';
import '../../../../core/widgets/app_text_field.dart';
import '../../data/marketplace_model.dart';
import '../../data/marketplace_repository.dart';
import '../../../../core/widgets/app_app_bar.dart';
import '../../../../core/theme/app_icon_size.dart';

const _categories = ['낚시대', '릴', '루어/채비', '보팅', '기타'];

class MarketplaceUploadScreen extends ConsumerStatefulWidget {
  /// [editItem]이 주어지면 수정 모드, 없으면 신규 등록 모드로 동작한다.
  const MarketplaceUploadScreen({super.key, this.editItem});
  final MarketplaceItem? editItem;

  @override
  ConsumerState<MarketplaceUploadScreen> createState() => _MarketplaceUploadScreenState();
}

class _MarketplaceUploadScreenState extends ConsumerState<MarketplaceUploadScreen> {
  final _titleCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  static const int _kMaxImages = 10; // 등록 가능 최대 사진 수
  String _category = '기타';
  String _tradeType = 'sell'; // sell=팝니다, buy=삽니다
  // 기존 URL과 새 파일이 섞일 수 있어 통합 타입으로 관리 (순서 = 표시 순서)
  final List<MarketplaceImageInput> _images = [];
  bool _loading = false;

  bool get _isBuy => _tradeType == 'buy';
  bool get _isEdit => widget.editItem != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editItem;
    if (e != null) {
      _titleCtrl.text = e.title;
      if (e.price > 0) _priceCtrl.text = _formatThousands(e.price);
      _descCtrl.text = e.description ?? '';
      _locationCtrl.text = e.location ?? '';
      _category = _categories.contains(e.category) ? e.category : '기타';
      _tradeType = e.tradeType;
      _images.addAll(e.imageUrls.map((u) => ExistingImageUrl(u)));
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _priceCtrl.dispose();
    _descCtrl.dispose();
    _locationCtrl.dispose();
    super.dispose();
  }

  /// 사진 추가 (최대 _kMaxImages장까지 append)
  Future<void> _addImages() async {
    if (_images.length >= _kMaxImages) {
      AppSnackBar.info(context, '사진은 최대 $_kMaxImages장까지 추가할 수 있습니다.');
      return;
    }
    final picker = ImagePicker();
    final remaining = _kMaxImages - _images.length;
    final picked = await picker.pickMultiImage(limit: remaining);
    if (picked.isEmpty) return;
    setState(() {
      _images.addAll(picked.map((x) => NewImageFile(File(x.path))));
      if (_images.length > _kMaxImages) _images.length = _kMaxImages;
    });
  }

  void _removeImage(int index) {
    setState(() => _images.removeAt(index));
  }

  void _openFullscreen(int index) {
    showDialog<void>(
      context: context,
      barrierColor: Colors.black,
      builder: (_) => _ImageFullscreen(image: _images[index]),
    );
  }

  Future<void> _submit() async {
    final title = _titleCtrl.text.trim();
    final priceText = _priceCtrl.text.trim().replaceAll(',', '');
    final price = int.tryParse(priceText) ?? 0;

    if (title.isEmpty) {
      AppSnackBar.info(context, '제목을 입력해주세요.');
      return;
    }
    if (_images.isEmpty) {
      AppSnackBar.info(context, '사진을 1장 이상 추가해주세요.');
      return;
    }
    // 팝니다는 가격 필수, 삽니다(희망가)는 0(미정) 허용
    if (!_isBuy && price <= 0) {
      AppSnackBar.info(context, '가격을 입력해주세요.');
      return;
    }

    setState(() => _loading = true);
    try {
      final repo = ref.read(marketplaceRepositoryProvider);
      final desc = _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim();
      final loc = _locationCtrl.text.trim().isEmpty ? null : _locationCtrl.text.trim();
      final e = widget.editItem;
      if (e == null) {
        // 신규 등록: 새로 고른 파일만 존재
        final files = _images.whereType<NewImageFile>().map((x) => x.file).toList();
        await repo.createItem(
          title: title,
          description: desc,
          price: price,
          imageFiles: files,
          category: _category,
          tradeType: _tradeType,
          location: loc,
        );
        ref.read(marketplaceListProvider.notifier).refresh();
      } else {
        await repo.updateItem(
          itemId: e.id,
          title: title,
          description: desc,
          price: price,
          images: _images,
          originalUrls: e.imageUrls,
          category: _category,
          tradeType: _tradeType,
          location: loc,
        );
        ref.read(marketplaceListProvider.notifier).refresh();
        ref.invalidate(myMarketplaceItemsProvider);
        ref.invalidate(userMarketplaceItemsProvider(e.userId));
      }
      if (mounted) {
        AppSnackBar.success(context, e == null ? '등록됐습니다!' : '수정됐습니다!');
        context.pop(e == null ? null : true);
      }
    } catch (e) {
      if (mounted) AppSnackBar.error(context, '${_isEdit ? '수정' : '등록'} 실패: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;

    return Scaffold(
      appBar: AppAppBar(title: _isEdit ? '중고거래 수정' : '중고거래 등록'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 거래 유형: 팝니다 / 삽니다
            _TradeTypeToggle(
              value: _tradeType,
              onChanged: (v) => setState(() => _tradeType = v),
            ),
            const SizedBox(height: 16),

            // 사진 개수 헤더
            Row(
              children: [
                const Icon(LucideIcons.image, size: AppIconSize.sm, color: Colors.grey),
                const SizedBox(width: 6),
                Text(
                  '사진 ${_images.length}/$_kMaxImages',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: _images.isEmpty
                        ? Colors.grey
                        : (isDark ? Colors.white : Colors.black87),
                  ),
                ),
                if (_images.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  Text(
                    '(드래그로 순서 변경 · X로 삭제 · 탭하면 크게)',
                    style: const TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),

            // 사진 영역
            if (_images.isEmpty)
              // 빈 상태: 추가 버튼
              GestureDetector(
                onTap: _addImages,
                child: Container(
                  height: 116,
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD)),
                  ),
                  child: const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.camera, color: Colors.grey),
                        SizedBox(height: 4),
                        Text('사진 추가 (최대 $_kMaxImages장)', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      ],
                    ),
                  ),
                ),
              )
            else
              // 사진 있을 때: 드래그 재정렬 가능한 가로 스트립
              SizedBox(
                height: 130,
                child: ReorderableListView.builder(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.only(right: 8),
                  buildDefaultDragHandles: true,
                  onReorder: (oldIndex, newIndex) {
                    setState(() {
                      // "추가" 타일이 포함된 가상 인덱스 범위이므로
                      // 실제 이미지 범위 안에서만 처리
                      if (oldIndex >= _images.length || newIndex > _images.length) return;
                      if (newIndex > oldIndex) newIndex--;
                      final img = _images.removeAt(oldIndex);
                      _images.insert(newIndex, img);
                    });
                  },
                  itemCount: _images.length + (_images.length < _kMaxImages ? 1 : 0),
                  itemBuilder: (ctx, i) {
                    // 마지막 아이템: "+ 사진 추가" 타일
                    if (i == _images.length) {
                      return GestureDetector(
                        key: const ValueKey('__add_tile__'),
                        onTap: _addImages,
                        child: Container(
                          width: 110,
                          height: 130,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD),
                            ),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(LucideIcons.plus, color: Colors.grey, size: AppIconSize.md),
                              SizedBox(height: 4),
                              Text('사진 추가', style: TextStyle(fontSize: 10, color: Colors.grey)),
                            ],
                          ),
                        ),
                      );
                    }

                    // 실제 이미지 타일
                    final img = _images[i];
                    final accentColor = context.accentColor;
                    final divColor = isDark ? const Color(0xFF333333) : const Color(0xFFDDDDDD);
                    return GestureDetector(
                      key: ValueKey(img is NewImageFile ? img.file.path : (img as ExistingImageUrl).url),
                      onTap: () => _openFullscreen(i),
                      child: Stack(
                        children: [
                          Container(
                            width: 110,
                            height: 130,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: i == 0 ? accentColor : divColor,
                                width: i == 0 ? 2 : 1,
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(7),
                              child: img is NewImageFile
                                  ? Image.file(img.file, fit: BoxFit.cover)
                                  : CachedNetworkImage(
                                      imageUrl: (img as ExistingImageUrl).url,
                                      fit: BoxFit.cover,
                                      width: 110,
                                      height: 130,
                                    ),
                            ),
                          ),
                          if (i == 0)
                            Positioned(
                              bottom: 4, left: 4,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: accentColor,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  '대표',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w700, color: Colors.black),
                                ),
                              ),
                            ),
                          Positioned(
                            top: 4, right: 12,
                            child: GestureDetector(
                              onTap: () => _removeImage(i),
                              child: Container(
                                width: 28, height: 28,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.6),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(LucideIcons.x, color: Colors.white, size: AppIconSize.md),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            const SizedBox(height: 16),

            // 제목
            AppTextField(controller: _titleCtrl, hint: '제목'),
            const SizedBox(height: 12),

            // 가격 (삽니다는 희망가, 선택)
            AppTextField(
              controller: _priceCtrl,
              hint: _isBuy ? '희망가 (원, 선택)' : '가격 (원)',
              keyboardType: TextInputType.number,
              inputFormatters: [_ThousandsFormatter()],
            ),
            const SizedBox(height: 12),

            // 카테고리
            DropdownButtonFormField<String>(
              value: _category,
              decoration: InputDecoration(
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              items: _categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: (v) => setState(() => _category = v ?? '기타'),
            ),
            const SizedBox(height: 12),

            // 거래 지역
            AppTextField(controller: _locationCtrl, hint: '거래 지역 (선택)'),
            const SizedBox(height: 12),

            // 설명
            AppTextField(
              controller: _descCtrl,
              hint: '상품 설명',
              maxLines: 5,
            ),
            const SizedBox(height: 24),

            AppButton(
              label: _isEdit ? '수정하기' : '등록하기',
              onPressed: _loading ? null : _submit,
              loading: _loading,
            ),
          ],
        ),
      ),
    );
  }
}

/// 이미지(기존 URL 또는 로컬 파일)를 풀스크린으로 띄우는 단순 다이얼로그 위젯
class _ImageFullscreen extends StatelessWidget {
  const _ImageFullscreen({required this.image});
  final MarketplaceImageInput image;

  @override
  Widget build(BuildContext context) {
    final img = image;
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          InteractiveViewer(
            minScale: 0.8,
            maxScale: 5.0,
            child: Center(
              child: img is NewImageFile
                  ? Image.file(img.file, fit: BoxFit.contain)
                  : Image.network((img as ExistingImageUrl).url, fit: BoxFit.contain),
            ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 8,
            right: 12,
            child: GestureDetector(
              onTap: () => Navigator.of(context).pop(),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
                child: const Icon(LucideIcons.x, color: Colors.white, size: AppIconSize.md),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 정수를 천단위 콤마 문자열로 변환 (수정 모드 가격 프리필용).
String _formatThousands(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// 숫자 입력에 천단위 콤마를 실시간으로 넣는 포매터.
class _ThousandsFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return const TextEditingValue();

    final number = int.parse(digits);
    final s = number.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    final formatted = buf.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// 팝니다/삽니다 세그먼트 토글
class _TradeTypeToggle extends StatelessWidget {
  const _TradeTypeToggle({required this.value, required this.onChanged});
  final String value; // sell | buy
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final accent = context.accentColor;
    final trackColor = isDark ? const Color(0xFF1C1C1E) : const Color(0xFFF0F0F0);

    Widget seg(String v, String label) {
      final selected = v == value;
      return Expanded(
        child: GestureDetector(
          onTap: () => onChanged(v),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? accent : Colors.transparent,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: selected
                    ? (isDark ? Colors.black : Colors.white)
                    : (isDark ? Colors.white70 : Colors.black54),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: trackColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          seg('sell', '팝니다'),
          seg('buy', '삽니다'),
        ],
      ),
    );
  }
}
