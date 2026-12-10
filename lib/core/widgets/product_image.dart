import 'package:flutter/material.dart';
import '../constants/app_assets.dart';
import '../services/api_service.dart';
import '../theme/app_colors.dart';

/// Widget gambar produk terpadu yang mendukung URL jaringan (hasil upload dari Web POS),
/// path relatif `/api/v1/...`, serta fallback aset lokal bawaan aplikasi.
class ProductImage extends StatelessWidget {
  final String imageUrl;
  final String fallbackAsset;
  final IconData fallbackIcon;
  final double fallbackIconSize;
  final double? width;
  final double? height;
  final BoxFit fit;

  const ProductImage({
    super.key,
    required this.imageUrl,
    this.fallbackAsset = AppAssets.breakfreeArenLatte,
    this.fallbackIcon = Icons.coffee_rounded,
    this.fallbackIconSize = 28,
    this.width,
    this.height,
    this.fit = BoxFit.cover,
  });

  static String? resolveNetworkUrl(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    if (trimmed.startsWith('/')) {
      return '${ApiService.baseOrigin}$trimmed';
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final networkUrl = resolveNetworkUrl(imageUrl);
    if (networkUrl != null) {
      return Image.network(
        networkUrl,
        width: width,
        height: height,
        fit: fit,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return Container(
            width: width,
            height: height,
            color: AppColors.cardBgColor,
            child: const Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: AppColors.primaryBrown,
                ),
              ),
            ),
          );
        },
        errorBuilder: (context, error, stackTrace) => _buildAssetOrIcon(),
      );
    }

    return _buildAssetOrIcon();
  }

  Widget _buildAssetOrIcon() {
    final trimmed = imageUrl.trim();
    final assetPath =
        (trimmed.isNotEmpty && !trimmed.startsWith('/') && !trimmed.startsWith('http'))
            ? trimmed
            : fallbackAsset;

    return Image.asset(
      assetPath,
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (context, error, stackTrace) => Container(
        width: width,
        height: height,
        color: AppColors.cardBgColor,
        child: Center(
          child: Icon(
            fallbackIcon,
            size: fallbackIconSize,
            color: AppColors.primaryBrown,
          ),
        ),
      ),
    );
  }
}
