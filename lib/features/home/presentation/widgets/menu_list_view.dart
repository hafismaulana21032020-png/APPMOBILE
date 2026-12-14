import 'package:flutter/material.dart';

import '../../../../core/constants/app_dimensions.dart';
import '../../../../core/routes/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_text_styles.dart';
import '../../../../core/widgets/product_image.dart';
import '../../domain/models/product_model.dart';
import '../../domain/services/favorite_service.dart';
import '../../domain/services/menu_service.dart';
import 'favorite_heart_button.dart';
import 'product_order_bottom_sheet.dart';

class MenuTabContent extends StatefulWidget {
  final String initialCategory;

  const MenuTabContent({
    super.key,
    this.initialCategory = 'Semua',
  });

  @override
  State<MenuTabContent> createState() => _MenuTabContentState();
}

class _MenuTabContentState extends State<MenuTabContent> {
  static const List<String> _bestSellerIds = [
    '2', // Breakfree Aren Latte
    '15', // Signature Matcha
    '35', // Nasi Ayam Crispy
    '40', // Mix Platter
  ];

  final TextEditingController _searchController = TextEditingController();
  late String _selectedCategory;
  String _searchQuery = '';

  List<String> get _categories => [
        'Semua',
        'Favorit',
        ...MenuService.instance.categories,
      ];

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.initialCategory;
    MenuService.instance.fetchMenu();
    FavoriteService.instance.fetchFavorites();
  }

  @override
  void didUpdateWidget(covariant MenuTabContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialCategory != oldWidget.initialCategory) {
      setState(() {
        _selectedCategory = widget.initialCategory;
      });
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<ProductModel> get _bestSellerItems {
    final catalog = MenuService.instance.allProducts;
    return _bestSellerIds
        .map(
          (id) => catalog.firstWhere(
            (item) => item.id == id,
            orElse: () => catalog.first,
          ),
        )
        .toList();
  }

  List<ProductModel> get _filteredItems {
    final query = _searchQuery.trim().toLowerCase();
    if (_selectedCategory == 'Favorit') {
      return FavoriteService.instance.resolvedFavoriteProducts.where((product) {
        return query.isEmpty ||
            product.name.toLowerCase().contains(query) ||
            product.description.toLowerCase().contains(query);
      }).toList();
    }
    return MenuService.instance.allProducts.where((product) {
      final matchesCategory = _selectedCategory == 'Semua' ||
          product.category.toLowerCase() == _selectedCategory.toLowerCase();
      final matchesQuery = query.isEmpty ||
          product.name.toLowerCase().contains(query) ||
          product.description.toLowerCase().contains(query);
      return matchesCategory && matchesQuery;
    }).toList();
  }

  String? _detailRouteForCategory(String category) {
    if (MenuService.isCoffeeCategory(category)) return AppRoutes.coffeeMenu;
    if (MenuService.isNonCoffeeCategory(category)) return AppRoutes.nonCoffee;
    if (MenuService.isFoodCategory(category)) return AppRoutes.foodMenu;
    if (MenuService.isSnackCategory(category)) return AppRoutes.snackMenu;
    return null;
  }

  void _showProductDetailSheet(ProductModel product) {
    if (!product.isAvailable) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Maaf, ${product.name} saat ini sedang habis (sold out).'),
          backgroundColor: const Color(0xFFC93B2B),
          duration: const Duration(seconds: 2),
        ),
      );
      return;
    }
    ProductOrderBottomSheet.show(context, product);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        MenuService.instance,
        FavoriteService.instance,
      ]),
      builder: (context, _) {
        final isAllDefaultView =
            _selectedCategory == 'Semua' && _searchQuery.trim().isEmpty;
        final filtered = _filteredItems;
        final detailRoute = _detailRouteForCategory(_selectedCategory);

        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(
            horizontal: AppDimensions.lg,
            vertical: AppDimensions.md,
          ),
          child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'BreakFree • Malang',
            style: AppTextStyles.brandSubtitle,
          ),
          const SizedBox(height: 4),
          const Text(
            'Daftar menu',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: AppColors.darkText,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Temukan teman yang pas untuk jeda kopimu.',
            style: TextStyle(
              fontSize: 12.5,
              color: AppColors.secondaryText,
            ),
          ),
          const SizedBox(height: 16),

          // Search Bar ('Cari nama menu...')
          Container(
            constraints: const BoxConstraints(minHeight: 46),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppColors.inputBorderColor, width: 1.0),
            ),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                setState(() {
                  _searchQuery = value;
                });
              },
              style: AppTextStyles.inputText,
              decoration: InputDecoration(
                hintText: 'Cari nama menu...',
                hintStyle: AppTextStyles.inputHint,
                prefixIcon: const Icon(
                  Icons.search,
                  color: AppColors.iconColor,
                  size: 21,
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppColors.secondaryText,
                        ),
                        onPressed: () {
                          _searchController.clear();
                          setState(() {
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Filter Kategori Horizontal (Sesuai Kategori POS Web, tanpa ShopeeFood)
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _categories.length,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, index) {
                final category = _categories[index];
                final isSelected = category == _selectedCategory;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedCategory = category;
                    });
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected ? AppColors.primaryBrown : Colors.white,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isSelected
                            ? Colors.transparent
                            : AppColors.inputBorderColor,
                        width: 1.0,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      category,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight:
                            isSelected ? FontWeight.bold : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.darkBrown,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 22),

          // Smooth AnimatedSwitcher when switching categories or searching
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, animation) {
              final slide = Tween<Offset>(
                begin: const Offset(0, 0.04),
                end: Offset.zero,
              ).animate(animation);
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(position: slide, child: child),
              );
            },
            child: Column(
              key: ValueKey<String>('$_selectedCategory|$_searchQuery'),
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (isAllDefaultView) ...[
                  const Text(
                    'Menu terlaris',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                      letterSpacing: -0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  const Text(
                    'Beberapa pilihan favorit untuk jedamu.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.secondaryText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ..._bestSellerItems.map(
                    (product) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _MenuCatalogCard(
                        product: product,
                        onTap: () => _showProductDetailSheet(product),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Semua menu',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: AppColors.darkText,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...MenuService.instance.categories.expand((categoryName) {
                    final catItems = MenuService.instance.allProducts
                        .where(
                          (item) =>
                              item.category.toLowerCase() ==
                              categoryName.toLowerCase(),
                        )
                        .toList();
                    if (catItems.isEmpty) return const <Widget>[];
                    return [
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              categoryName,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryBrown,
                              ),
                            ),
                            Text(
                              '${catItems.length} menu',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.secondaryText,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      ...catItems.map(
                        (product) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _MenuCatalogCard(
                            product: product,
                            onTap: () => _showProductDetailSheet(product),
                          ),
                        ),
                      ),
                    ];
                  }),
                ] else ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          _searchQuery.trim().isNotEmpty
                              ? 'Hasil pencarian (${filtered.length})'
                              : 'Menu $_selectedCategory',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.bold,
                            color: AppColors.darkText,
                          ),
                        ),
                      ),
                      if (detailRoute != null) ...[
                        const SizedBox(width: 8),
                        GestureDetector(
                          onTap: () => Navigator.pushNamed(context, detailRoute),
                          child: const Text(
                            'Lihat lengkap',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkBrown,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                      child: Center(
                        child: Column(
                          children: [
                            Icon(
                              _selectedCategory == 'Favorit'
                                  ? Icons.favorite_border_rounded
                                  : Icons.search_off_rounded,
                              size: 36,
                              color: AppColors.secondaryText.withValues(alpha: 0.7),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              _selectedCategory == 'Favorit'
                                  ? 'Belum ada menu favorit.\nKetuk ikon hati pada menu pilihanmu.'
                                  : 'Menu tidak ditemukan',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppColors.secondaryText),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ...filtered.map(
                      (product) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _MenuCatalogCard(
                          product: product,
                          onTap: () => _showProductDetailSheet(product),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),

          // Padding bawah agar item terakhir tidak tertutup floating cart
          const SizedBox(height: 80),
        ],
      ),
    );
      },
    );
  }
}

class _MenuCatalogCard extends StatelessWidget {
  final ProductModel product;
  final VoidCallback onTap;

  const _MenuCatalogCard({
    required this.product,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isAvailable = product.isAvailable;
    final displayTitle =
        product.tag != null ? '${product.name} (${product.tag})' : product.name;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Opacity(
          opacity: isAvailable ? 1.0 : 0.65,
          child: Ink(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isAvailable ? Colors.white : const Color(0xFFECEAE5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isAvailable ? AppColors.inputBorderColor : const Color(0xFFD6D1C7),
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ColorFiltered(
                          colorFilter: isAvailable
                              ? const ColorFilter.mode(Colors.transparent, BlendMode.multiply)
                              : const ColorFilter.mode(Colors.grey, BlendMode.saturation),
                          child: ProductImage(
                            imageUrl: product.image,
                            fallbackIcon: Icons.coffee_rounded,
                            fallbackIconSize: 26,
                          ),
                        ),
                        if (!isAvailable)
                          Container(
                            color: Colors.black.withValues(alpha: 0.45),
                            child: Center(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFC93B2B),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: const Text(
                                  'SOLD OUT',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        displayTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.bold,
                          color: isAvailable ? AppColors.darkText : const Color(0xFF8C827A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${product.formattedPrice} · ${product.category}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isAvailable ? AppColors.secondaryText : const Color(0xFF8C827A),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                          if (!isAvailable) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFEBEE),
                                borderRadius: BorderRadius.circular(4),
                                border: Border.all(color: const Color(0xFFFFCDD2)),
                              ),
                              child: const Text(
                                'Sold Out',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFFC62828),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FavoriteHeartButton(
                  product: product,
                  size: 20,
                  withBackground: false,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

