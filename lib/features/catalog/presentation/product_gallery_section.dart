import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/constants/app_strings.dart';
import 'package:speedygo_merchant_app/core/errors/app_exception.dart';
import 'package:speedygo_merchant_app/core/media/merchant_image_picker.dart';
import 'package:speedygo_merchant_app/core/media/merchant_media_epoch.dart';
import 'package:speedygo_merchant_app/features/access/data/merchant_api.dart';
import 'package:speedygo_merchant_app/features/auth/application/auth_infrastructure.dart';
import 'package:speedygo_merchant_app/features/catalog/presentation/product_image_crop_screen.dart';

/// C09 multi-image gallery for an existing product.
///
/// Every action calls the backend immediately (append = pending upload →
/// promote, reorder, cover, delete) and re-renders from the server response.
/// Index 0 is the cover, which Customer reads as `images[0]`.
class ProductGallerySection extends ConsumerStatefulWidget {
  const ProductGallerySection({
    super.key,
    required this.merchantId,
    required this.branchId,
    required this.productId,
    required this.canManage,
    this.productName,
    this.onChanged,
    this.picker = pickMerchantImage,
  });

  final String merchantId;
  final String branchId;
  final String productId;
  final bool canManage;
  final String? productName;

  /// Called after a successful write with the new server-ordered gallery.
  final ValueChanged<ProductGallery>? onChanged;

  /// Injection point for tests; defaults to the shared merchant picker.
  final Future<MerchantPickedImage?> Function(BuildContext context) picker;

  @override
  ConsumerState<ProductGallerySection> createState() =>
      _ProductGallerySectionState();
}

class _ProductGallerySectionState extends ConsumerState<ProductGallerySection> {
  ProductGallery? _gallery;
  final _bytes = <String, Uint8List?>{};
  var _loading = true;
  var _busy = false;
  String? _error;

  MerchantClient get _api => ref.read(merchantApiProvider);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    try {
      final gallery = await _api.listProductGallery(
        merchantId: widget.merchantId,
        branchId: widget.branchId,
        productId: widget.productId,
      );
      await _apply(gallery);
      if (mounted) setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = AppStrings.catalogGalleryError;
      });
    }
  }

  Future<void> _apply(ProductGallery gallery) async {
    final ids = gallery.images.map((i) => i.id).toSet();
    _bytes.removeWhere((id, _) => !ids.contains(id));
    if (mounted) setState(() => _gallery = gallery);
    for (final image in gallery.images) {
      if (_bytes.containsKey(image.id)) continue;
      Uint8List? bytes;
      try {
        bytes = await _api.fetchProductGalleryImageBytes(
          merchantId: widget.merchantId,
          branchId: widget.branchId,
          productId: widget.productId,
          imageId: image.id,
        );
      } catch (_) {
        bytes = null;
      }
      if (!mounted) return;
      setState(() => _bytes[image.id] = bytes);
    }
  }

  Future<void> _run(Future<ProductGallery> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final gallery = await action();
      bumpMerchantMediaEpoch(ref);
      await _apply(gallery);
      widget.onChanged?.call(gallery);
      if (mounted) setState(() => _busy = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e is AppException ? e.message : AppStrings.catalogGalleryError;
      });
    }
  }

  Future<void> _add() async {
    if (_busy) return;
    final picked = await widget.picker(context);
    if (picked == null || !mounted) return;
    final result = await Navigator.of(context).push<ProductImageCropResult>(
      MaterialPageRoute(
        builder: (_) => ProductImageCropScreen(
          bytes: picked.bytes,
          productName: widget.productName,
          allowRemove: false,
        ),
      ),
    );
    final cropped = result?.image;
    if (cropped == null || !mounted) return;
    await _run(() async {
      final uploaded = await _api.uploadProductImageContent(
        merchantId: widget.merchantId,
        branchId: widget.branchId,
        productId: widget.productId,
        filename: cropped.filename,
        contentType: cropped.contentType,
        bytes: cropped.bytes,
      );
      return _api.addProductGalleryImage(
        merchantId: widget.merchantId,
        branchId: widget.branchId,
        productId: widget.productId,
        uploadReference: uploaded.uploadReference,
      );
    });
  }

  Future<void> _setCover(ProductGalleryImage image) => _run(
    () => _api.setProductGalleryCover(
      merchantId: widget.merchantId,
      branchId: widget.branchId,
      productId: widget.productId,
      imageId: image.id,
    ),
  );

  Future<void> _delete(ProductGalleryImage image) => _run(
    () => _api.deleteProductGalleryImage(
      merchantId: widget.merchantId,
      branchId: widget.branchId,
      productId: widget.productId,
      imageId: image.id,
    ),
  );

  Future<void> _move(int index, int delta) {
    final images = _gallery!.images;
    final target = index + delta;
    if (target < 0 || target >= images.length) return Future.value();
    final ids = images.map((i) => i.id).toList();
    final moved = ids.removeAt(index);
    ids.insert(target, moved);
    return _run(
      () => _api.reorderProductGallery(
        merchantId: widget.merchantId,
        branchId: widget.branchId,
        productId: widget.productId,
        imageIds: ids,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final gallery = _gallery;
    final images = gallery?.images ?? const <ProductGalleryImage>[];
    final max = gallery?.maxImages ?? 8;
    final full = images.length >= max;
    return Column(
      key: const Key('product-gallery'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                AppStrings.catalogGalleryTitle,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (gallery != null)
              Text(
                AppStrings.catalogGalleryCount(images.length, max),
                key: const Key('product-gallery-count'),
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.onSurfaceVariant,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_loading)
          const Center(child: CircularProgressIndicator())
        else if (images.isEmpty)
          Text(
            AppStrings.catalogGalleryEmpty,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.onSurfaceVariant,
            ),
          )
        else
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < images.length; i++)
                _GalleryTile(
                  key: Key('product-gallery-tile-${images[i].id}'),
                  image: images[i],
                  bytes: _bytes[images[i].id],
                  canManage: widget.canManage,
                  enabled: !_busy,
                  canMoveEarlier: i > 0,
                  canMoveLater: i < images.length - 1,
                  onSetCover: () => _setCover(images[i]),
                  onMoveEarlier: () => _move(i, -1),
                  onMoveLater: () => _move(i, 1),
                  onDelete: () => _delete(images[i]),
                ),
            ],
          ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Text(
            _error!,
            key: const Key('product-gallery-error'),
            style: theme.textTheme.bodySmall?.copyWith(color: AppColors.error),
          ),
        ],
        if (widget.canManage && !_loading) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            key: const Key('product-gallery-add'),
            onPressed: (_busy || full) ? null : _add,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.add_photo_alternate_outlined),
            label: Text(
              full
                  ? AppStrings.catalogGalleryLimit
                  : AppStrings.catalogGalleryAdd,
            ),
          ),
        ],
      ],
    );
  }
}

class _GalleryTile extends StatelessWidget {
  const _GalleryTile({
    super.key,
    required this.image,
    required this.bytes,
    required this.canManage,
    required this.enabled,
    required this.canMoveEarlier,
    required this.canMoveLater,
    required this.onSetCover,
    required this.onMoveEarlier,
    required this.onMoveLater,
    required this.onDelete,
  });

  final ProductGalleryImage image;
  final Uint8List? bytes;
  final bool canManage;
  final bool enabled;
  final bool canMoveEarlier;
  final bool canMoveLater;
  final VoidCallback onSetCover;
  final VoidCallback onMoveEarlier;
  final VoidCallback onMoveLater;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget action(
      String key,
      IconData icon,
      String tooltip,
      VoidCallback? onTap,
    ) {
      return IconButton(
        key: Key('$key-${image.id}'),
        visualDensity: VisualDensity.compact,
        iconSize: 18,
        tooltip: tooltip,
        icon: Icon(icon),
        onPressed: enabled ? onTap : null,
      );
    }

    return SizedBox(
      width: 168,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: AspectRatio(
              aspectRatio: 1,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bytes != null && bytes!.isNotEmpty)
                    Image.memory(bytes!, fit: BoxFit.cover, gaplessPlayback: true)
                  else
                    const ColoredBox(
                      color: AppColors.surfaceContainerLow,
                      child: Icon(
                        Icons.image_outlined,
                        color: AppColors.outline,
                      ),
                    ),
                  if (image.isCover)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        key: Key('product-gallery-cover-badge-${image.id}'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          AppStrings.catalogGalleryCover,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (canManage)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                action(
                  'product-gallery-earlier',
                  Icons.arrow_back,
                  AppStrings.catalogGalleryMoveEarlier,
                  canMoveEarlier ? onMoveEarlier : null,
                ),
                action(
                  'product-gallery-later',
                  Icons.arrow_forward,
                  AppStrings.catalogGalleryMoveLater,
                  canMoveLater ? onMoveLater : null,
                ),
                action(
                  'product-gallery-cover',
                  image.isCover ? Icons.star : Icons.star_border,
                  AppStrings.catalogGallerySetCover,
                  image.isCover ? null : onSetCover,
                ),
                action(
                  'product-gallery-delete',
                  Icons.delete_outline,
                  AppStrings.catalogGalleryDelete,
                  onDelete,
                ),
              ],
            ),
        ],
      ),
    );
  }
}
