import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speedygo_merchant_app/app/theme/app_theme.dart';
import 'package:speedygo_merchant_app/core/media/merchant_media_byte_cache.dart';
import 'package:speedygo_merchant_app/core/media/merchant_media_epoch.dart';
import 'package:speedygo_merchant_app/features/access/application/access_controller.dart';
import 'package:speedygo_merchant_app/features/auth/application/auth_infrastructure.dart';
import 'package:speedygo_merchant_app/features/catalog/data/catalog_models.dart';

/// Loads a bound product photograph with Merchant JWT (not Customer routes).
class MerchantProductThumb extends ConsumerStatefulWidget {
  const MerchantProductThumb({
    super.key,
    required this.product,
    this.size = 52,
    this.width,
    this.preferCardVariant = true,
  });

  final CatalogProduct product;

  /// Height, and width unless [width] is set.
  final double size;
  final double? width;

  /// List thumbs request `?variant=card`; editors/gallery keep full bytes.
  final bool preferCardVariant;

  @override
  ConsumerState<MerchantProductThumb> createState() =>
      _MerchantProductThumbState();
}

class _MerchantProductThumbState extends ConsumerState<MerchantProductThumb> {
  Uint8List? _bytes;
  var _loading = false;
  var _failed = false;
  int? _loadedEpoch;
  String? _cacheKey;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  @override
  void didUpdateWidget(covariant MerchantProductThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.product.id != widget.product.id ||
        oldWidget.product.hasImage != widget.product.hasImage ||
        oldWidget.preferCardVariant != widget.preferCardVariant) {
      _bytes = null;
      _failed = false;
      _loadedEpoch = null;
      _cacheKey = null;
      _load();
    }
  }

  String _key({
    required String merchantId,
    required String branchId,
    required int epoch,
  }) {
    final variant = widget.preferCardVariant ? 'card' : 'full';
    return 'product|$merchantId|$branchId|${widget.product.id}|$variant|$epoch';
  }

  Future<void> _load({bool force = false}) async {
    if (!mounted) return;
    final epoch = ref.read(merchantMediaEpochProvider);
    if (!force && _loadedEpoch == epoch && (_bytes != null || _failed)) {
      return;
    }
    if (!widget.product.hasImage) {
      if (mounted) {
        setState(() {
          _bytes = null;
          _loading = false;
          _failed = false;
          _loadedEpoch = epoch;
        });
      }
      return;
    }
    final access = ref.read(accessControllerProvider);
    final membership = access.membership;
    final branchId =
        access.selectedBranch?.id ??
        (widget.product.branchId.isNotEmpty ? widget.product.branchId : null);
    if (membership == null || branchId == null) return;

    final cache = ref.read(merchantMediaByteCacheProvider);
    final key = _key(
      merchantId: membership.merchantId,
      branchId: branchId,
      epoch: epoch,
    );
    if (!force) {
      final hit = cache[key];
      if (hit != null) {
        if (mounted) {
          setState(() {
            _bytes = hit;
            _loading = false;
            _failed = false;
            _loadedEpoch = epoch;
            _cacheKey = key;
          });
        }
        return;
      }
    }

    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final bytes = await ref
          .read(merchantApiProvider)
          .fetchProductImageBytes(
            merchantId: membership.merchantId,
            branchId: branchId,
            productId: widget.product.id,
            variant: widget.preferCardVariant ? 'card' : null,
          );
      if (!mounted) return;
      if (bytes != null && bytes.isNotEmpty) {
        cache[key] = bytes;
      }
      setState(() {
        _bytes = bytes;
        _loading = false;
        _failed = bytes == null || bytes.isEmpty;
        _loadedEpoch = epoch;
        _cacheKey = key;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _bytes = null;
        _loading = false;
        _failed = true;
        _loadedEpoch = epoch;
        _cacheKey = key;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(merchantMediaEpochProvider, (prev, next) {
      if (prev != next) {
        _load(force: true);
      }
    });
    final available = widget.product.available;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final w = widget.width ?? widget.size;
    final decodeW = mediaDecodePx(w, dpr);
    return Container(
      width: w,
      height: widget.size,
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(MerchantLayout.radiusLg),
        border: Border.all(
          color: AppColors.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: _bytes != null
          ? Image.memory(
              _bytes!,
              key: ValueKey<String>(_cacheKey ?? widget.product.id),
              fit: BoxFit.cover,
              width: w,
              height: widget.size,
              gaplessPlayback: true,
              cacheWidth: decodeW,
            )
          : _loading
          ? ColoredBox(
              color: AppColors.surfaceContainerLow,
              child: const Center(
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            )
          : _failed
          ? InkWell(
              onTap: () => _load(force: true),
              child: const Icon(
                Icons.refresh,
                size: 20,
                color: AppColors.onSurfaceVariant,
              ),
            )
          : Icon(
              Icons.inventory_2_outlined,
              size: 22,
              color: available ? AppColors.onSurfaceVariant : AppColors.outline,
            ),
    );
  }
}
