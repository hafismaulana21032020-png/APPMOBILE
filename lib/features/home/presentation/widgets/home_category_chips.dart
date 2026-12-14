import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../controllers/home_tab_controller.dart';

class _CategoryChipItem {
  final String label;
  final String targetCategory;
  final IconData icon;

  const _CategoryChipItem({
    required this.label,
    required this.targetCategory,
    required this.icon,
  });
}

class HomeCategoryChips extends StatelessWidget {
  const HomeCategoryChips({super.key});

  static const List<_CategoryChipItem> _items = [
    _CategoryChipItem(
      label: 'Semua Menu',
      targetCategory: 'Semua',
      icon: Icons.grid_view_rounded,
    ),
    _CategoryChipItem(
      label: 'Espresso Based',
      targetCategory: 'Espresso Based',
      icon: Icons.local_cafe_rounded,
    ),
    _CategoryChipItem(
      label: 'Hot Coffee',
      targetCategory: 'Hot Coffee',
      icon: Icons.coffee_rounded,
    ),
    _CategoryChipItem(
      label: 'Ice Cube',
      targetCategory: 'Ice Cube',
      icon: Icons.ac_unit_rounded,
    ),
    _CategoryChipItem(
      label: 'Hot Coklat',
      targetCategory: 'Hot Coklat',
      icon: Icons.emoji_food_beverage_rounded,
    ),
    _CategoryChipItem(
      label: 'Seneng Teh',
      targetCategory: 'Seneng Teh',
      icon: Icons.local_drink_rounded,
    ),
    _CategoryChipItem(
      label: 'Signature',
      targetCategory: 'Signature',
      icon: Icons.auto_awesome_rounded,
    ),
    _CategoryChipItem(
      label: 'Herbal',
      targetCategory: 'Herbal',
      icon: Icons.spa_rounded,
    ),
    _CategoryChipItem(
      label: 'Moctails',
      targetCategory: 'Moctails',
      icon: Icons.local_bar_rounded,
    ),
    _CategoryChipItem(
      label: 'Indomie',
      targetCategory: 'Indomie',
      icon: Icons.ramen_dining_rounded,
    ),
    _CategoryChipItem(
      label: 'Nasi',
      targetCategory: 'Nasi',
      icon: Icons.rice_bowl_rounded,
    ),
    _CategoryChipItem(
      label: 'Paket Hemat',
      targetCategory: 'Paket Hemat',
      icon: Icons.inventory_2_rounded,
    ),
    _CategoryChipItem(
      label: 'Snack',
      targetCategory: 'Snack',
      icon: Icons.cookie_rounded,
    ),
    _CategoryChipItem(
      label: 'Adds Ons',
      targetCategory: 'Adds Ons',
      icon: Icons.add_circle_outline_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 38,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: _items.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final item = _items[index];

          return Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: () {
                HomeTabController.instance.selectTab(
                  1,
                  category: item.targetCategory,
                );
              },
              borderRadius: BorderRadius.circular(20),
              child: Ink(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: AppColors.borderLight,
                    width: 1,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.025),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      item.icon,
                      size: 16,
                      color: item.label == 'Semua Menu'
                          ? const Color(0xFFE65100)
                          : AppColors.primaryBrown,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.label,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.darkText,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
