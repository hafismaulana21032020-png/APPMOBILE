import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/services/api_service.dart';
import '../../data/menu_data.dart';
import '../models/product_model.dart';
import 'favorite_service.dart';

/// Single source of truth untuk katalog menu, foto upload Web POS, harga,
/// dan status ketersediaan (Sold Out / Ready) yang tersinkronisasi dengan MySQL via backend.
class MenuService extends ChangeNotifier {
  MenuService._() {
    _initializeDefaults();
    fetchMenu(force: true);
    startAutoSync();
  }

  static final MenuService instance = MenuService._();

  static const Map<String, String> _canonicalAliases = {
    'hot choco ori': 'hot coklat ori',
    'choco milk': 'hot coklat milk',
    'leci tea': 'lychee tea',
    'signature moca': 'signature mocca',
    'wedang uwuh': 'mahaken/wedang uwuh',
    'bramasta': 'bramastra/cinamon',
    'kopi susu': 'kopi susu sarijan',
    'kopi hitam': 'kopi hitam sarijan',
    'cube ori': 'cube coffee ori',
    'cube moca': 'cube coffee mocca',
    'cube tiramisu': 'cube coffee tiramisu',
    'nasi goreng': 'nasi goreng telur',
    'nasi ayam crispy': 'nasi ayam krispi',
    'nasi ayam paket': 'nasi ayam krispi + es teh',
    'nasi telur paket': 'nasi telur barendo + es teh',
    'mie goreng paket': 'indomie goreng + es teh',
    'mie nyemek paket': 'indomie nyemek + es teh',
    'mini pau': 'mini pao',
    'manggo orange twist': 'mango orange twist',
  };

  final Map<String, bool> _availabilityById = {};
  final Map<String, bool> _availabilityByName = {};
  final Set<String> _soldOutIds = {};
  final Set<String> _soldOutNames = {};
  final Map<String, ProductModel> _backendById = {};
  final Map<String, ProductModel> _backendByExactName = {};
  final Map<String, ProductModel> _backendByNormName = {};
  List<ProductModel> _allProducts = List.from(breakfreeMenuItems);
  bool _isLoading = false;
  DateTime? _lastFetched;
  Timer? _autoSyncTimer;

  List<ProductModel> get allProducts => List.unmodifiable(_allProducts);
  bool get isLoading => _isLoading;

  void startAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      fetchMenu(force: true);
    });
  }

  void stopAutoSync() {
    _autoSyncTimer?.cancel();
    _autoSyncTimer = null;
  }

  static bool _isRemoteOrUploadImage(String raw) {
    final trimmed = raw.trim();
    return trimmed.startsWith('http://') ||
        trimmed.startsWith('https://') ||
        trimmed.startsWith('/api/v1/');
  }

  static bool _isShopeeFoodEntry(ProductModel item) {
    final cat = item.category.trim().toLowerCase();
    final name = item.name.trim().toLowerCase();
    return cat == 'shopeefood' || name.startsWith('sf ');
  }

  /// Normalisasi nama produk untuk mencocokkan variasi penamaan POS Web vs Mobile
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

  static String _mapCategoryForMobile(String rawCategory) {
    final c = rawCategory.trim().toLowerCase();
    if (c.contains('espresso') || c.contains('coffee') || c == 'kopi' || c.contains('ice cube')) {
      return 'kopi';
    }
    if (c.contains('coklat') ||
        c.contains('tea') ||
        c.contains('teh') ||
        c.contains('signature') ||
        c.contains('moctail') ||
        c.contains('mocktail') ||
        c.contains('herbal') ||
        c == 'non-kopi') {
      return 'Non-Kopi';
    }
    if (c.contains('indomie') ||
        c.contains('nasi') ||
        c.contains('paket') ||
        c.contains('makan') ||
        c.contains('add')) {
      return 'Makanan';
    }
    if (c.contains('snack')) {
      return 'Snack';
    }
    return 'Non-Kopi';
  }

  static String _mapSubcategoryForMobile(ProductModel item, String mobileCategory) {
    final existing = item.subcategory?.trim();
    if (existing != null && existing.isNotEmpty) return existing;

    final rawCat = item.category.trim().toLowerCase();
    final name = item.name.trim().toLowerCase();
    if (mobileCategory == 'kopi') {
      if (rawCat.contains('cube') || name.contains('cube')) return 'Ice Cube';
      if (rawCat.contains('hot')) return 'Hot Coffee';
      return 'Ice Coffee';
    }
    if (mobileCategory == 'Non-Kopi') {
      if (rawCat.contains('coklat') || rawCat.contains('herbal')) return 'Coklat';
      if (rawCat.contains('teh') || rawCat.contains('tea') || rawCat.contains('moctail')) {
        return 'Teh & Buah';
      }
      return 'Signature';
    }
    if (mobileCategory == 'Makanan') {
      if (rawCat.contains('nyemek') || name.contains('nyemek')) return 'Nyemek';
      if (rawCat.contains('indomie') || name.contains('indomie')) return 'Goreng';
      if (rawCat.contains('add')) return 'Add-ons';
      return 'Paket';
    }
    return 'Camilan Favorit';
  }

  static String _fallbackAssetForCategory(String mobileCategory) {
    switch (mobileCategory) {
      case 'Non-Kopi':
        return AppAssets.grapeFizz;
      case 'Makanan':
        return AppAssets.nasiGorengTelur;
      case 'Snack':
        return AppAssets.coffeeBanner;
      default:
        return AppAssets.breakfreeArenLatte;
    }
  }

  void _initializeDefaults() {
    for (final item in breakfreeMenuItems) {
      _availabilityById[item.id] = true;
      final norm = normalizeName(item.name);
      _availabilityByName[norm] = true;
      _availabilityByName[item.name.trim().toLowerCase()] = true;
    }
  }

  ProductModel? _findBackendMatch(ProductModel localItem) {
    final byId = _backendById[localItem.id];
    if (byId != null) return byId;

    final lower = localItem.name.trim().toLowerCase();
    final byExact = _backendByExactName[lower];
    if (byExact != null) return byExact;

    final aliasedLower = _canonicalAliases.entries
        .where((e) => e.value == lower)
        .map((e) => _backendByExactName[e.key])
        .whereType<ProductModel>()
        .firstOrNull;
    if (aliasedLower != null) return aliasedLower;

    final canon = _canonicalKey(localItem.name);
    if (canon.isNotEmpty) {
      return _backendByNormName[canon];
    }
    return null;
  }

  /// Sinkronisasi katalog menu, foto unggahan Web POS, harga, status Sold Out, dan favorit dari MySQL
  Future<void> fetchMenu({bool force = false}) async {
    if (!force && _lastFetched != null && DateTime.now().difference(_lastFetched!).inSeconds < 3) {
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
        final List<ProductModel> parsedList = [];

        for (final raw in list) {
          if (raw is Map<String, dynamic>) {
            final p = ProductModel.fromJson(raw);
            parsedList.add(p);

            final isSf = _isShopeeFoodEntry(p);
            final rawId = p.id.toString();
            final rawName = p.name.trim().toLowerCase();
            final norm = normalizeName(p.name);
            final canon = _canonicalKey(p.name);

            if (!isSf) {
              nextById[rawId] = p;
              nextByExactName[rawName] = p;
              if (norm.isNotEmpty) nextByNormName[norm] = p;
              if (canon.isNotEmpty) nextByNormName[canon] = p;

              _availabilityById[rawId] = p.isAvailable;
              _availabilityByName[rawName] = p.isAvailable;
              _availabilityByName[norm] = p.isAvailable;

              if (!p.isAvailable) {
                newSoldOutIds.add(rawId);
                newSoldOutNames.add(rawName);
                if (norm.isNotEmpty) newSoldOutNames.add(norm);
                if (canon.isNotEmpty) newSoldOutNames.add(canon);
              }
            }
          }
        }

        if (parsedList.isNotEmpty) {
          FavoriteService.instance.syncFromProductsList(parsedList);
        }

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

        final matchedBackendIds = <String>{};
        final resolvedLocal = breakfreeMenuItems.map((localItem) {
          final match = _findBackendMatch(localItem);
          if (match != null) {
            matchedBackendIds.add(match.id);
          }
          return resolveProduct(localItem);
        }).toList();

        // Tambahkan menu baru dari Web POS (non-ShopeeFood) yang belum ada di data lokal
        final extraBackendProducts = <ProductModel>[];
        for (final be in parsedList) {
          if (_isShopeeFoodEntry(be) || matchedBackendIds.contains(be.id)) {
            continue;
          }
          final mobileCat = _mapCategoryForMobile(be.category);
          final mobileSub = _mapSubcategoryForMobile(be, mobileCat);
          final resolvedImg = be.image.isNotEmpty
              ? be.image
              : _fallbackAssetForCategory(mobileCat);
          extraBackendProducts.add(
            be.copyWith(
              category: mobileCat,
              subcategory: mobileSub,
              image: resolvedImg,
              isAvailable: be.isAvailable,
              isFavorite: FavoriteService.instance.isFavorite(be.id, be.name) || be.isFavorite,
            ),
          );
        }

        _allProducts = [...resolvedLocal, ...extraBackendProducts];
        _lastFetched = DateTime.now();
        notifyListeners();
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

  /// Ambil model produk dengan foto terbaru (jika sudah diupload di Web POS),
  /// harga terbaru, status ketersediaan, dan status favorit.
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
        : item.image;

    final resolvedPrice = (match != null && match.price > 0) ? match.price : item.price;
    final resolvedDesc = (match != null && match.description.trim().isNotEmpty)
        ? match.description
        : item.description;

    return item.copyWith(
      image: resolvedImage,
      price: resolvedPrice,
      description: resolvedDesc,
      isAvailable: isAvail,
      isFavorite: isFav,
    );
  }
}
