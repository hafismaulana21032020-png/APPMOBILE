import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/services/api_service.dart';
import '../../data/menu_data.dart';
import '../models/product_model.dart';
import 'favorite_service.dart';

/// Single source of truth untuk katalog menu Mobile App.
/// Disamakan 1:1 dengan kategori dan menu POS Web (tanpa ShopeeFood) serta tersinkronisasi
/// otomatis dengan Cloudinary/backend MySQL.
class MenuService extends ChangeNotifier {
  MenuService._() {
    _initializeDefaults();
    fetchMenu(force: true);
    startAutoSync();
  }

  static final MenuService instance = MenuService._();

  static const Map<String, String> _canonicalAliases = {
    'hot coklat ori': 'hot choco ori',
    'hot coklat milk': 'choco milk',
    'lychee tea': 'leci tea',
    'signature mocca': 'signature moca',
    'mahaken/wedang uwuh': 'wedang uwuh',
    'bramastra/cinamon': 'bramasta',
    'kopi susu sarijan': 'kopi susu',
    'kopi hitam sarijan': 'kopi hitam',
    'cube coffee ori': 'cube ori',
    'cube coffee mocca': 'cube moca',
    'cube coffee tiramisu': 'cube tiramisu',
    'nasi goreng telur': 'nasi goreng',
    'nasi ayam krispi': 'nasi ayam crispy',
    'nasi ayam krispi + es teh': 'nasi ayam paket',
    'nasi telur barendo + es teh': 'nasi telur paket',
    'indomie goreng + es teh': 'mie goreng paket',
    'indomie nyemek + es teh': 'mie nyemek paket',
    'mini pao': 'mini pau',
    'mango orange twist': 'manggo orange twist',
  };

  final Map<String, bool> _availabilityById = {};
  final Map<String, bool> _availabilityByName = {};
  final Set<String> _soldOutIds = {};
  final Set<String> _soldOutNames = {};
  final Map<String, ProductModel> _backendById = {};
  final Map<String, ProductModel> _backendByExactName = {};
  final Map<String, ProductModel> _backendByNormName = {};
  late final Map<String, ProductModel> _localById;
  late final Map<String, ProductModel> _localByNormName;
  List<ProductModel> _allProducts = List.from(breakfreeMenuItems);
  String _lastCatalogSignature = '';
  bool _isLoading = false;
  DateTime? _lastFetched;
  Timer? _autoSyncTimer;

  List<ProductModel> get allProducts => List.unmodifiable(_allProducts);
  bool get isLoading => _isLoading;

  /// Urutan kategori POS Web untuk Mobile App (tidak pernah memasukkan ShopeeFood).
  List<String> get categories {
    final ordered = <String>[];
    final seen = <String>{};

    for (final cat in breakfreeCategories) {
      if (_allProducts.any((p) => p.category.toLowerCase() == cat.toLowerCase())) {
        ordered.add(cat);
        seen.add(cat.toLowerCase());
      }
    }

    for (final p in _allProducts) {
      final cat = p.category.trim();
      if (cat.isEmpty || _isShopeeCategory(cat)) continue;
      if (seen.add(cat.toLowerCase())) {
        ordered.add(cat);
      }
    }

    return ordered.isEmpty ? List.from(breakfreeCategories) : ordered;
  }

  void startAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 8), (_) {
      fetchMenu(force: true);
    });
  }

  void stopAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  static bool isCoffeeCategory(String category) {
    final c = category.trim().toLowerCase();
    return c == 'espresso based' ||
        c == 'hot coffee' ||
        c == 'hot coffe' ||
        c == 'ice cube' ||
        c == 'kopi';
  }

  static bool isNonCoffeeCategory(String category) {
    final c = category.trim().toLowerCase();
    return c == 'hot coklat' ||
        c == 'seneng teh' ||
        c == 'signature' ||
        c == 'herbal' ||
        c == 'moctails' ||
        c == 'mocktails' ||
        c == 'non-kopi';
  }

  static bool isFoodCategory(String category) {
    final c = category.trim().toLowerCase();
    return c == 'indomie' ||
        c == 'nasi' ||
        c == 'paket hemat' ||
        c == 'adds ons' ||
        c == 'add ons' ||
        c == 'makanan';
  }

  static bool isSnackCategory(String category) {
    return category.trim().toLowerCase() == 'snack';
  }

  static bool _isRemoteOrUploadImage(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('/api/v1/');
  }

  static bool _isShopeeCategory(String category) {
    return category.trim().toLowerCase().contains('shopee');
  }

  static bool _isShopeeFoodEntry(ProductModel item) {
    final name = item.name.trim().toLowerCase();
    return _isShopeeCategory(item.category) || name.startsWith('sf ');
  }

  static String _normalizePosCategory(String rawCategory) {
    final trimmed = rawCategory.trim();
    if (trimmed.isEmpty) return 'Espresso Based';
    if (trimmed.toLowerCase() == 'hot coffe') return 'Hot Coffee';
    return trimmed;
  }

  /// Normalisasi nama produk untuk mencocokkan variasi penamaan POS Web vs Mobile.
  static String normalizeName(String name) {
    var s = name.trim().toLowerCase();
    s = s.replaceAll('sf ', '');
    s = s.replaceAll('breakfree ', '');
    s = s.replaceAll('krispi', 'crispy');
    s = s.replaceAll('pau', 'pao');
    s = s.replaceAll('choco', 'coklat');
    s = s.replaceAll('leci', 'lychee');
    s = s.replaceAll('mocca', 'moca');
    s = s.replaceAll('manggo', 'mango');
    s = s.replaceAll('sarijan', '');
    s = s.replaceAll(RegExp(r'\s*\+\s*es\s*teh.*'), ' paket');
    s = s.replaceAll(RegExp(r'\s*\+\s*telur.*'), '');
    s = s.replaceAll(RegExp(r'\s*\([^)]*\)'), '');
    s = s.replaceAll(RegExp(r'\s+'), ' ').trim();
    return s;
  }

  static String _canonicalKey(String name) {
    final lower = name.trim().toLowerCase();
    final aliased = _canonicalAliases[lower] ?? lower;
    return normalizeName(aliased);
  }

  static String _inferSubcategory(ProductModel item, String category) {
    final existing = item.subcategory?.trim();
    if (existing != null && existing.isNotEmpty) return existing;

    final c = category.toLowerCase();
    final name = item.name.trim().toLowerCase();
    if (c == 'hot coffee' || c == 'hot coffe') return 'Hot Coffee';
    if (c == 'espresso based') return 'Ice Coffee';
    if (c == 'ice cube') return 'Ice Cube';
    if (c == 'hot coklat' || c == 'herbal') return 'Coklat';
    if (c == 'seneng teh' || c == 'moctails' || c == 'mocktails') return 'Teh & Buah';
    if (c == 'signature') return 'Signature';
    if (c == 'indomie') return name.contains('nyemek') ? 'Nyemek' : 'Goreng';
    if (c == 'nasi' || c == 'paket hemat') return 'Paket';
    if (c == 'adds ons' || c == 'add ons') return 'Add-ons';
    if (c == 'snack') return 'Camilan Favorit';
    return category;
  }

  static String _fallbackAssetForCategory(String category) {
    if (isNonCoffeeCategory(category)) {
      final c = category.toLowerCase();
      if (c == 'hot coklat') return AppAssets.cubeMoca;
      if (c == 'herbal') return AppAssets.cubeOri;
      if (c == 'signature') return AppAssets.caramelMacchiato;
      return AppAssets.grapeFizz;
    }
    if (isFoodCategory(category)) {
      return AppAssets.nasiGorengTelur;
    }
    if (isSnackCategory(category)) {
      return AppAssets.coffeeBanner;
    }
    if (category.toLowerCase() == 'ice cube') {
      return AppAssets.cubeOri;
    }
    return AppAssets.breakfreeArenLatte;
  }

  static int _categoryOrderIndex(String category) {
    final idx = breakfreeCategories.indexWhere(
      (c) => c.toLowerCase() == category.toLowerCase(),
    );
    return idx == -1 ? breakfreeCategories.length : idx;
  }

  void _initializeDefaults() {
    _localById = {};
    _localByNormName = {};
    for (final item in breakfreeMenuItems) {
      _localById[item.id] = item;
      _localByNormName[_canonicalKey(item.name)] = item;
      _availabilityById[item.id] = true;
      final norm = normalizeName(item.name);
      _availabilityByName[norm] = true;
      _availabilityByName[item.name.trim().toLowerCase()] = true;
    }
  }

  ProductModel? _findLocalFallback(ProductModel item) {
    return _localById[item.id] ?? _localByNormName[_canonicalKey(item.name)];
  }

  ProductModel? _findBackendMatch(ProductModel item) {
    final byId = _backendById[item.id];
    if (byId != null) return byId;

    final lower = item.name.trim().toLowerCase();
    final byExact = _backendByExactName[lower];
    if (byExact != null) return byExact;

    final aliasedLower = _canonicalAliases.entries
        .where((e) => e.value == lower)
        .map((e) => _backendByExactName[e.key])
        .whereType<ProductModel>()
        .firstOrNull;
    if (aliasedLower != null) return aliasedLower;

    final canon = _canonicalKey(item.name);
    if (canon.isNotEmpty) {
      return _backendByNormName[canon];
    }
    return null;
  }

  static String _buildCatalogSignature(List<ProductModel> items) {
    return items
        .map(
          (p) =>
              '${p.id}|${p.name}|${p.price}|${p.category}|${p.image}|${p.isAvailable ? 1 : 0}|${p.isFavorite ? 1 : 0}',
        )
        .join(';');
  }

  /// Sinkronisasi katalog menu, foto upload Cloudinary/Web POS, harga, status Sold Out, dan favorit dari MySQL.
  Future<void> fetchMenu({bool force = false}) async {
    if (_isLoading) return;
    if (!force &&
        _lastFetched != null &&
        DateTime.now().difference(_lastFetched!).inSeconds < 5) {
      return;
    }

    _isLoading = true;
    try {
      final res = await ApiService.instance.getProducts();
      if (res['success'] == true && res['products'] is List) {
        final list = res['products'] as List;

        final Set<String> newSoldOutIds = {};
        final Set<String> newSoldOutNames = {};
        final Map<String, ProductModel> nextById = {};
        final Map<String, ProductModel> nextByExactName = {};
        final Map<String, ProductModel> nextByNormName = {};
        final List<ProductModel> posProducts = [];

        for (final raw in list) {
          if (raw is Map<String, dynamic>) {
            final p = ProductModel.fromJson(raw);
            if (_isShopeeFoodEntry(p)) {
              continue;
            }

            final normalizedCategory = _normalizePosCategory(p.category);
            final localFallback = _findLocalFallback(p);
            final resolvedSub = _inferSubcategory(
              p.copyWith(subcategory: p.subcategory ?? localFallback?.subcategory),
              normalizedCategory,
            );
            final resolvedImg = _isRemoteOrUploadImage(p.image)
                ? p.image
                : (localFallback?.image.isNotEmpty == true
                    ? localFallback!.image
                    : _fallbackAssetForCategory(normalizedCategory));
            final resolvedDesc = p.description.trim().isNotEmpty
                ? p.description
                : (localFallback?.description ?? 'Menu pilihan khas BreakFree Coffee.');

            final syncedProduct = p.copyWith(
              category: normalizedCategory,
              subcategory: resolvedSub,
              image: resolvedImg,
              description: resolvedDesc,
              isAvailable: p.isAvailable,
              isFavorite:
                  FavoriteService.instance.isFavorite(p.id, p.name) || p.isFavorite,
            );

            posProducts.add(syncedProduct);

            final rawId = syncedProduct.id.toString();
            final rawName = syncedProduct.name.trim().toLowerCase();
            final norm = normalizeName(syncedProduct.name);
            final canon = _canonicalKey(syncedProduct.name);

            nextById[rawId] = syncedProduct;
            nextByExactName[rawName] = syncedProduct;
            if (norm.isNotEmpty) nextByNormName[norm] = syncedProduct;
            if (canon.isNotEmpty) nextByNormName[canon] = syncedProduct;

            _availabilityById[rawId] = syncedProduct.isAvailable;
            _availabilityByName[rawName] = syncedProduct.isAvailable;
            _availabilityByName[norm] = syncedProduct.isAvailable;

            if (!syncedProduct.isAvailable) {
              newSoldOutIds.add(rawId);
              newSoldOutNames.add(rawName);
              if (norm.isNotEmpty) newSoldOutNames.add(norm);
              if (canon.isNotEmpty) newSoldOutNames.add(canon);
            }
          }
        }

        if (posProducts.isNotEmpty) {
          FavoriteService.instance.syncFromProductsList(posProducts);

          posProducts.sort((a, b) {
            final catCmp =
                _categoryOrderIndex(a.category).compareTo(_categoryOrderIndex(b.category));
            if (catCmp != 0) return catCmp;
            final aId = int.tryParse(a.id) ?? 999999;
            final bId = int.tryParse(b.id) ?? 999999;
            return aId.compareTo(bId);
          });

          _soldOutIds
            ..clear()
            ..addAll(newSoldOutIds);
          _soldOutNames
            ..clear()
            ..addAll(newSoldOutNames);
          _backendById
            ..clear()
            ..addAll(nextById);
          _backendByExactName
            ..clear()
            ..addAll(nextByExactName);
          _backendByNormName
            ..clear()
            ..addAll(nextByNormName);

          final nextSignature = _buildCatalogSignature(posProducts);
          _allProducts = posProducts;
          _lastFetched = DateTime.now();
          if (nextSignature != _lastCatalogSignature) {
            _lastCatalogSignature = nextSignature;
            notifyListeners();
          }
          return;
        }

        _lastFetched = DateTime.now();
      }
    } catch (e) {
      debugPrint('MenuService fetchMenu error: $e');
    } finally {
      _isLoading = false;
    }
  }

  bool isProductAvailable(ProductModel product) {
    if (isSoldOut(product.id, product.name)) {
      return false;
    }
    return product.isAvailable;
  }

  bool isSoldOut(String id, String name) {
    if (_soldOutIds.contains(id)) {
      return true;
    }

    final lower = name.trim().toLowerCase();
    if (_soldOutNames.contains(lower)) {
      return true;
    }

    final norm = normalizeName(name);
    if (norm.isNotEmpty && _soldOutNames.contains(norm)) {
      return true;
    }

    final canon = _canonicalKey(name);
    if (canon.isNotEmpty && _soldOutNames.contains(canon)) {
      return true;
    }

    return false;
  }

  /// Ambil model produk dengan foto terbaru, harga terbaru, status ketersediaan, dan favorit.
  ProductModel resolveProduct(ProductModel item) {
    final match = _findBackendMatch(item);
    final isAvail = match != null ? match.isAvailable : isProductAvailable(item);
    final isFav = FavoriteService.instance.isFavorite(
          match?.id ?? item.id,
          item.name,
        ) ||
        FavoriteService.instance.isFavorite(item.id, item.name);

    final resolvedImage = (match != null && _isRemoteOrUploadImage(match.image))
        ? match.image
        : (item.image.isNotEmpty ? item.image : _fallbackAssetForCategory(item.category));

    final resolvedPrice = (match != null && match.price > 0) ? match.price : item.price;
    final resolvedDesc = (match != null && match.description.trim().isNotEmpty)
        ? match.description
        : item.description;

    return item.copyWith(
      category: match?.category ?? _normalizePosCategory(item.category),
      image: resolvedImage,
      price: resolvedPrice,
      description: resolvedDesc,
      isAvailable: isAvail,
      isFavorite: isFav,
    );
  }
}
