import 'package:eClassify/data/repositories/engagement/user_engagement_repository.dart';
import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/cubits/category/fetch_category_cubit.dart';
import 'package:eClassify/data/model/category_model.dart';
import 'package:eClassify/data/model/item/item_filter.dart';
import 'package:eClassify/data/model/item/item_list.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/ui_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

final ValueNotifier<int> homeQuickFilterIndex = ValueNotifier<int>(0);

class HomeSearchField extends StatefulWidget {
  const HomeSearchField({super.key});

  @override
  State<HomeSearchField> createState() => _HomeSearchFieldState();
}

class _HomeSearchFieldState extends State<HomeSearchField> {
  static const List<_HomeQuickFilter> _quickFilters = [
    _HomeQuickFilter(
      title: 'Motors',
      hint: 'Search for Motors',
      searchKeyword: 'motors',
      cards: [
        _QuickCardData(
          title: 'Cars',
          label: 'Cars',
          icon: Icons.directions_car_filled_outlined,
          searchKeyword: 'car',
        ),
        _QuickCardData(
          title: 'Bikes',
          label: 'Bikes',
          icon: Icons.two_wheeler_outlined,
          searchKeyword: 'bike',
        ),
        _QuickCardData(
          title: 'Spare Parts',
          label: 'Spare',
          icon: Icons.build_circle_outlined,
          searchKeyword: 'spare parts',
        ),
        _QuickCardData(
          title: 'Trucks',
          label: 'Trucks',
          icon: Icons.local_shipping_outlined,
          searchKeyword: 'truck',
        ),
      ],
    ),
    _HomeQuickFilter(
      title: 'Electronics',
      hint: 'Search for Electronics',
      searchKeyword: 'electronics',
      cards: [
        _QuickCardData(
          title: 'Mobile Phones',
          label: 'Mobiles',
          icon: Icons.smartphone,
          searchKeyword: 'mobile',
        ),
        _QuickCardData(
          title: 'Laptops',
          label: 'Laptops',
          icon: Icons.laptop_mac,
          searchKeyword: 'laptop',
        ),
        _QuickCardData(
          title: 'Appliances',
          label: 'Home',
          icon: Icons.kitchen_outlined,
          searchKeyword: 'appliance',
        ),
        _QuickCardData(
          title: 'Cameras',
          label: 'Cameras',
          icon: Icons.photo_camera_outlined,
          searchKeyword: 'camera',
        ),
      ],
    ),
    _HomeQuickFilter(
      title: 'Property',
      hint: 'Search for Property',
      searchKeyword: 'property',
      cards: [
        _QuickCardData(
          title: 'Houses',
          label: 'Houses',
          icon: Icons.home_work_outlined,
          searchKeyword: 'house',
        ),
        _QuickCardData(
          title: 'Plots',
          label: 'Plots',
          icon: Icons.terrain_outlined,
          searchKeyword: 'plot',
        ),
        _QuickCardData(
          title: 'Shops',
          label: 'Shops',
          icon: Icons.storefront_outlined,
          searchKeyword: 'shop',
        ),
        _QuickCardData(
          title: 'Apartments',
          label: 'Apartments',
          icon: Icons.apartment_outlined,
          searchKeyword: 'apartment',
        ),
      ],
    ),
  ];

  int _selectedIndex = 0;

  String _normalize(String value) =>
      value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');

  _CategoryMatch? _findCategory(
    List<CategoryModel> categories,
    Set<String> candidates, {
    bool rootOnly = false,
    List<CategoryModel> prefixPath = const [],
  }) {
    final normalizedCandidates = candidates.map(_normalize).toSet();

    for (final category in categories) {
      final name = _normalize(category.name ?? '');
      if (normalizedCandidates.contains(name)) {
        return _CategoryMatch(category, [...prefixPath, category]);
      }
    }

    if (rootOnly) return null;

    for (final category in categories) {
      final match = _findCategory(
        category.children ?? const [],
        normalizedCandidates,
        prefixPath: [...prefixPath, category],
      );

      if (match != null) return match;
    }

    return null;
  }

  _CategoryMatch? _findParentForFilter(
    FetchCategorySuccess categoryState,
    _HomeQuickFilter filter,
  ) {
    final candidates = <String>{
      filter.title,
      if (filter.searchKeyword != null) filter.searchKeyword!,
    };

    if (filter.title == 'Motors') {
      candidates.addAll({'Vehicles', 'Vehicle'});
    }

    return _findCategory(categoryState.categories, candidates, rootOnly: true);
  }

  void _openSearch(
    BuildContext context, {
    _HomeQuickFilter? filter,
    _QuickCardData? card,
  }) {
    final selectedFilter = filter ?? _quickFilters[_selectedIndex];
    final categoryState = context.read<FetchCategoryCubit>().state;

    if (categoryState is! FetchCategorySuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Categories are still loading. Try again.'),
        ),
      );
      return;
    }

    final parentMatch = _findParentForFilter(categoryState, selectedFilter);

    if (parentMatch == null) {
      return;
    }

    _CategoryMatch? childMatch;

    if (card != null) {
      final cardCandidates = <String>{
        card.title,
        card.label,
        card.searchKeyword,
      };

      childMatch = _findCategory(
        parentMatch.category.children ?? const [],
        cardCandidates,
        prefixPath: parentMatch.path,
      );

      childMatch ??= _findCategory(categoryState.categories, cardCandidates);
    }

    final selectedMatch = childMatch ?? parentMatch;

    Navigator.pushNamed(
      context,
      Routes.itemsList,
      arguments: CategoryMetaData(
        title: card?.title ?? selectedFilter.title,
        categoryId: selectedMatch.category.id.toString(),
        categoryIds: selectedMatch.path
            .map((category) => category.id.toString())
            .toList(),
        filter: ItemFilter(category: selectedMatch.category),
        search: card != null && childMatch == null ? card.searchKeyword : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final selectedFilter = _quickFilters[_selectedIndex];

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.color.secondaryColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.color.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: List.generate(
              _quickFilters.length,
              (index) => Expanded(
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    end: index == _quickFilters.length - 1 ? 0 : 8,
                  ),
                  child: _FilterButton(
                    title: _quickFilters[index].title,
                    isSelected: index == _selectedIndex,
                    onTap: () {
                      if (_selectedIndex == index) return;

                      setState(() {
                        _selectedIndex = index;
                      });

                      homeQuickFilterIndex.value = index;

                      const engagementRepository = UserEngagementRepository();

                      if (index == 0) {
                        engagementRepository.track('motors');
                      } else if (index == 1) {
                        engagementRepository.track('electronics');
                      } else if (index == 2) {
                        engagementRepository.track('property');
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: () => _openSearch(context),
                  child: IgnorePointer(
                    child: TextField(
                      decoration: InputDecoration(
                        hintText: selectedFilter.hint,
                        hintStyle: TextStyle(
                          color: context.color.textLightColor,
                        ),
                        prefixIcon: Icon(
                          Icons.search,
                          color: context.color.territoryColor,
                        ),
                        constraints: const BoxConstraints(maxHeight: 48),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Material(
                color: context.color.secondaryColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: BorderSide(color: context.color.borderColor),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    UiUtils.checkUser(
                      context: context,
                      onNotGuest: () {
                        Navigator.pushNamed(context, Routes.favoritesScreen);
                      },
                    );
                  },
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Icon(
                      Icons.favorite_outline,
                      color: context.color.textDefaultColor,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: SizedBox(
              key: ValueKey('${selectedFilter.title}-categories'),
              height: 104,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                itemCount: selectedFilter.cards.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final card = selectedFilter.cards[index];

                  return _QuickProductCard(
                    card: card,
                    onTap: () => _openSearch(context, card: card),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoryMatch {
  const _CategoryMatch(this.category, this.path);

  final CategoryModel category;
  final List<CategoryModel> path;
}

class _FilterButton extends StatelessWidget {
  final String title;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterButton({
    required this.title,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final selectedBackground = isDark
        ? const Color(0xFFF4F5F7)
        : context.color.territoryColor;

    final selectedText = isDark ? const Color(0xFF17263B) : Colors.white;

    final unselectedText = context.color.textDefaultColor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 54,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? selectedBackground : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? (isDark
                        ? const Color(0xFFE2E5EA)
                        : context.color.territoryColor)
                  : Colors.transparent,
            ),
          ),
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? selectedText : unselectedText,
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeQuickFilter {
  const _HomeQuickFilter({
    required this.title,
    required this.hint,
    required this.cards,
    this.searchKeyword,
  });

  final String title;
  final String hint;
  final String? searchKeyword;
  final List<_QuickCardData> cards;
}

class _QuickCardData {
  const _QuickCardData({
    required this.title,
    required this.label,
    required this.icon,
    required this.searchKeyword,
  });

  final String title;
  final String label;
  final IconData icon;
  final String searchKeyword;
}

class _QuickProductCard extends StatelessWidget {
  const _QuickProductCard({required this.card, required this.onTap});

  final _QuickCardData card;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        width: 92,
        decoration: BoxDecoration(
          color: context.color.secondaryColor,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.color.borderColor),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: context.color.territoryColor.withValues(alpha: 0.12),
              ),
              child: Icon(
                card.icon,
                size: 22,
                color: context.color.territoryColor,
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: Text(
                card.label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.font.small - 1,
                  fontWeight: FontWeight.w600,
                  color: context.color.textDefaultColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
