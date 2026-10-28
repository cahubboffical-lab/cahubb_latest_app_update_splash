// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'package:eClassify/data/model/item/item_model.dart';
import 'dart:async';
import 'dart:convert';

import 'package:eClassify/app_config.dart';
import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/cubits/auth/user_profile_cubit.dart';
import 'package:eClassify/data/cubits/category/fetch_category_cubit.dart';
import 'package:eClassify/data/cubits/chat/blocked_users_list_cubit.dart';
import 'package:eClassify/data/cubits/chat/get_buyer_chat_users_cubit.dart';
import 'package:eClassify/data/cubits/currency/fetch_currencies_cubit.dart';
import 'package:eClassify/data/cubits/favorite/favorite_cubit.dart';
import 'package:eClassify/data/cubits/fuel_prices/fetch_fuel_prices_cubit.dart';
import 'package:eClassify/data/cubits/home/fetch_home_all_items_cubit.dart';
import 'package:eClassify/data/cubits/home/fetch_home_screen_cubit.dart';
import 'package:eClassify/data/cubits/item/job_application/fetch_job_application_cubit.dart';
import 'package:eClassify/data/cubits/location/leaf_location_cubit.dart';
import 'package:eClassify/data/cubits/news/fetch_news_cubit.dart';
import 'package:eClassify/data/cubits/slider_cubit.dart';
import 'package:eClassify/data/cubits/system/fetch_system_settings_cubit.dart';
import 'package:eClassify/data/model/location/leaf_location.dart';
import 'package:eClassify/data/model/item/item_list.dart';
import 'package:eClassify/data/model/system_settings_model.dart';
import 'package:eClassify/ui/screens/home/mixins/root_location_resolver_mixin.dart';
import 'package:eClassify/ui/screens/home/slider_widget.dart';
import 'package:eClassify/ui/screens/home/widgets/category_widget_home.dart';
import 'package:eClassify/ui/screens/home/widgets/featured_section_widget.dart';
import 'package:eClassify/ui/screens/home/widgets/fuel_prices_card.dart';
import 'package:eClassify/ui/screens/home/widgets/home_services_widget.dart';
import 'package:eClassify/ui/screens/home/widgets/home_search.dart';
import 'package:eClassify/ui/screens/home/widgets/item_card_widget.dart';
import 'package:eClassify/ui/screens/home/widgets/location_widget.dart';
import 'package:eClassify/ui/screens/home/widgets/latest_news_section.dart';
import 'package:eClassify/ui/screens/widgets/errors/no_internet.dart';
import 'package:eClassify/ui/screens/widgets/errors/something_went_wrong.dart';
import 'package:eClassify/ui/screens/widgets/shimmer_loading_container.dart';
import 'package:eClassify/ui/screens/widgets/startup_ad_dialog.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/app_session.dart';
import 'package:eClassify/utils/constant.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/extensions/lib/gap.dart';
import 'package:eClassify/utils/helper_utils.dart';
import 'package:eClassify/utils/hive_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:staggered_grid_view/flutter_staggered_grid_view.dart';

const double sidePadding = 10;
const double topPatternCoverageHeight = 132;

class HomeScreen extends StatefulWidget {
  final String? from;

  const HomeScreen({super.key, this.from});

  @override
  HomeScreenState createState() => HomeScreenState();
}

class HomeScreenState extends State<HomeScreen>
    with
        AutomaticKeepAliveClientMixin<HomeScreen>,
        WidgetsBindingObserver,
        RootLocationResolverMixin {
  @override
  bool get wantKeepAlive => true;

  final ScrollController _scrollController = ScrollController();
  Timer? _allItemsFetchTimer;
  Timer? _secondaryApiTimer;
  String? _lastPrimaryFetchKey;
  String? _lastAllItemsFetchKey;

  @override
  void initState() {
    super.initState();

    initializeSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _showStartupAd();
      loadInitialInfo();
      _scheduleSecondaryApiCalls();
    });
  }

  void _showStartupAd() {
    if (!AppSession.claimStartupAdRequest()) return;
    StartupAdPlacement.fetchAndShow(context);
  }

  void _scheduleSecondaryApiCalls() {
    if (!HiveUtils.isUserAuthenticated()) return;

    _secondaryApiTimer?.cancel();
    _secondaryApiTimer = Timer(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      _initialApiCalls();
    });
  }

  void _initialApiCalls() {
    context.read<FavoriteCubit>().getFavorite();
    context.read<GetBuyerChatListCubit>().fetch();
    context.read<FetchJobApplicationCubit>().fetchApplications(
      itemId: 0,
      isMyJobApplications: true,
    );
    context.read<BlockedUsersListCubit>().blockedUsersList();
    if (widget.from != 'profile_screen') {
      context.read<UserProfileCubit>().getUserProfile();
    }
    HelperUtils.maybeSubscribeToTopics();
  }

  void loadInitialInfo({bool force = false}) {
    _fetchPrimaryHomeData(location: AppSession.currentLocation, force: force);
    _scheduleAllItemsFetch(
      location: AppSession.currentLocation,
      force: force,
      delay: force ? Duration.zero : const Duration(milliseconds: 350),
    );
    context.read<FetchCategoryCubit>().fetchCategories();
    context.read<FetchFuelPricesCubit>().fetch();
    context.read<FetchNewsCubit>().fetch();
  }

  void _fetchPrimaryHomeData({LeafLocation? location, bool force = false}) {
    final effectiveLocation = location ?? AppConfig.defaultLocation;
    final fetchKey = _locationRequestKey(effectiveLocation);

    if (!force && _lastPrimaryFetchKey == fetchKey) {
      return;
    }

    _lastPrimaryFetchKey = fetchKey;
    context.read<FetchHomeScreenCubit>().fetch(location: effectiveLocation);
    context.read<SliderCubit>().fetchSliders(location: effectiveLocation);
  }

  void _scheduleAllItemsFetch({
    LeafLocation? location,
    bool force = false,
    Duration delay = const Duration(milliseconds: 350),
  }) {
    final effectiveLocation = location ?? AppConfig.defaultLocation;
    final fetchKey = _locationRequestKey(effectiveLocation);

    if (!force && _lastAllItemsFetchKey == fetchKey) {
      return;
    }

    _allItemsFetchTimer?.cancel();
    _allItemsFetchTimer = Timer(delay, () {
      if (!mounted) return;
      _fetchAllItems(location: effectiveLocation, force: force);
    });
  }

  void _fetchAllItems({required LeafLocation location, bool force = false}) {
    final fetchKey = _locationRequestKey(location);
    if (!force && _lastAllItemsFetchKey == fetchKey) {
      return;
    }

    _lastAllItemsFetchKey = fetchKey;
    context.read<FetchHomeAllItemsCubit>().fetch(location: location);
  }

  String _locationRequestKey(LeafLocation location) {
    return jsonEncode(location.toApiJson());
  }

  @override
  void dispose() {
    _allItemsFetchTimer?.cancel();
    _secondaryApiTimer?.cancel();
    _scrollController.dispose();
    super.dispose();
  }

  void initializeSettings() {
    final settingsCubit = context.read<FetchSystemSettingsCubit>();
    if (!bool.fromEnvironment(
      Constant.forceDisableDemoMode,
      defaultValue: false,
    )) {
      Constant.isDemoModeOn =
          settingsCubit.getSetting(SystemSetting.demoMode) ?? false;
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return BlocListener<LeafLocationCubit, LeafLocation?>(
      listener: (context, state) {
        _fetchPrimaryHomeData(location: state);
        _scheduleAllItemsFetch(location: state);
        context.read<FetchCurrenciesCubit>().fetchCurrencies();
      },
      child: SafeArea(
        child: Scaffold(
          appBar: AppBar(
            elevation: 0,
            leadingWidth: double.maxFinite,
            leading: Padding(
              padding: EdgeInsetsDirectional.only(
                start: sidePadding,
                end: sidePadding,
              ),
              child: const LocationWidget(),
            ),
            backgroundColor: Colors.transparent,
            actions: [
              IconButton(
                tooltip: 'Notifications',
                onPressed: () {
                  Navigator.pushNamed(context, Routes.notificationPage);
                },
                icon: Icon(
                  Icons.notifications_none_rounded,
                  color: context.color.textDefaultColor,
                ),
              ),
            ],
          ),
          backgroundColor: Colors.transparent,
          body: Stack(
            children: [
              Positioned.fill(
                top: topPatternCoverageHeight,
                child: ColoredBox(color: context.color.primaryColor),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: sidePadding),
                child: RefreshIndicator(
                  triggerMode: RefreshIndicatorTriggerMode.anywhere,
                  color: context.color.territoryColor,
                  onRefresh: () async => loadInitialInfo(force: true),
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    controller: _scrollController,
                    slivers: [
                      const SliverToBoxAdapter(child: HomeSearchField()),
                      const SliverToBoxAdapter(child: SliderWidget()),
                      const SliverToBoxAdapter(child: CategoryWidgetHome()),
                      SliverToBoxAdapter(
                        child: ValueListenableBuilder<int>(
                          valueListenable: homeQuickFilterIndex,
                          builder: (context, selectedIndex, child) {
                            if (selectedIndex != 0) {
                              return const SizedBox.shrink();
                            }

                            return const HomeServicesWidget();
                          },
                        ),
                      ),
                      BlocBuilder<FetchHomeScreenCubit, FetchHomeScreenState>(
                        builder: (context, state) {
                          if (state is FetchHomeScreenSuccess) {
                            if (state.sections.isNotEmpty)
                              return SliverList.builder(
                                itemCount: state.sections.length,
                                itemBuilder: (context, index) {
                                  return FeaturedSectionWidget(
                                    section: state.sections[index],
                                  );
                                },
                              );
                            else
                              return SliverToBoxAdapter(
                                child: const SizedBox(),
                              );
                          }
                          if (state is FetchHomeScreenFail) {
                            if (state.error == 'no-internet') {
                              return SliverToBoxAdapter(
                                child: NoInternet(onRetry: loadInitialInfo),
                              );
                            }
                            return SliverToBoxAdapter(
                              child: SomethingWentWrong(),
                            );
                          }
                          return SliverToBoxAdapter(child: shimmerEffect());
                        },
                      ),
                      SliverToBoxAdapter(
                        child:
                            BlocBuilder<
                              FetchHomeAllItemsCubit,
                              FetchHomeAllItemsState
                            >(
                              builder: (context, state) {
                                if (state is FetchHomeAllItemsSuccess) {
                                  final isGlobalList =
                                      state.message?.contains('No Ads found') ??
                                      false;
                                  if (isGlobalList) {
                                    return Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10.0,
                                      ),
                                      child: CustomText(
                                        state.message!,
                                        fontSize: context.font.large,
                                        textAlign: TextAlign.center,
                                      ),
                                    );
                                  }
                                }
                                return const SizedBox.shrink();
                              },
                            ),
                      ),
                      const _ListingsHeader(),
                      AllItemsWidget(onTapRetry: loadInitialInfo),
                      const SliverToBoxAdapter(child: LatestNewsSection()),
                      const SliverToBoxAdapter(child: FuelPricesSection()),
                      SliverToBoxAdapter(
                        child: const SizedBox(height: kToolbarHeight / 2),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget shimmerEffect() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: CustomShimmer(height: 20, width: 150),
          ),
          10.vGap,
          SizedBox(
            height: 214,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: 5,
              physics: NeverScrollableScrollPhysics(),
              scrollDirection: Axis.horizontal,
              itemBuilder: (context, index) {
                return const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomShimmer(height: 147, width: 250, borderRadius: 10),
                    CustomShimmer(
                      height: 15,
                      width: 90,
                      margin: EdgeInsetsDirectional.only(top: 8),
                    ),
                    const CustomShimmer(
                      height: 14,
                      width: 230,
                      margin: EdgeInsetsDirectional.only(top: 8),
                    ),
                    const CustomShimmer(
                      height: 14,
                      width: 200,
                      margin: EdgeInsetsDirectional.only(top: 8),
                    ),
                  ],
                );
              },
              separatorBuilder: (context, index) => 10.hGap,
            ),
          ),
        ],
      ),
    );
  }
}

class AllItemsWidget extends StatelessWidget {
  const AllItemsWidget({required this.onTapRetry, super.key});

  final VoidCallback onTapRetry;

  String _normalizeCategory(String value) {
    return value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  int? _findRootCategoryId(FetchCategorySuccess state, Set<String> names) {
    final normalizedNames = names.map(_normalizeCategory).toSet();

    for (final category in state.categories) {
      final categoryName = _normalizeCategory(category.name ?? '');

      if (normalizedNames.contains(categoryName)) {
        return category.id;
      }
    }

    return null;
  }

  bool _belongsToRoot(ItemModel item, int? rootId) {
    if (rootId == null) return false;

    if (item.categoryId == rootId) {
      return true;
    }

    final rawIds = item.allCategoryIds ?? '';

    final ids = RegExp(r'\d+')
        .allMatches(rawIds)
        .map((match) => int.tryParse(match.group(0) ?? ''))
        .whereType<int>()
        .toSet();

    return ids.contains(rootId);
  }

  List<ItemModel> _filterItems(
    BuildContext context,
    List<ItemModel> source,
    int selectedIndex,
  ) {
    final categoryState = context.read<FetchCategoryCubit>().state;

    if (categoryState is! FetchCategorySuccess) {
      return source;
    }

    final motorsId = _findRootCategoryId(categoryState, {
      'Motors',
      'Vehicles',
      'Vehicle',
    });

    final propertyId = _findRootCategoryId(categoryState, {'Property'});

    switch (selectedIndex) {
      // Motors
      case 0:
        return source.where((item) => _belongsToRoot(item, motorsId)).toList();

      // Electronics = everything except Motors + Property
      case 1:
        return source
            .where(
              (item) =>
                  !_belongsToRoot(item, motorsId) &&
                  !_belongsToRoot(item, propertyId),
            )
            .toList();

      // Property
      case 2:
        return source
            .where((item) => _belongsToRoot(item, propertyId))
            .toList();

      default:
        return source;
    }
  }

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: BlocBuilder<FetchHomeAllItemsCubit, FetchHomeAllItemsState>(
        builder: (context, state) {
          if (state is FetchHomeAllItemsSuccess) {
            return ValueListenableBuilder<int>(
              valueListenable: homeQuickFilterIndex,
              builder: (context, selectedIndex, child) {
                final filteredItems = _filterItems(
                  context,
                  state.items,
                  selectedIndex,
                );

                final orderedItems = [...filteredItems]
                  ..sort((a, b) {
                    final aFeatured = a.isFeature == true ? 1 : 0;
                    final bFeatured = b.isFeature == true ? 1 : 0;

                    if (aFeatured != bFeatured) {
                      return bFeatured.compareTo(aFeatured);
                    }

                    return 0;
                  });

                final visibleItems = orderedItems
                    .take(4)
                    .toList(growable: false);

                if (visibleItems.isEmpty) {
                  return const SizedBox.shrink();
                }

                return StaggeredGridView.countBuilder(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: visibleItems.length,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  itemBuilder: (context, index) {
                    final item = visibleItems[index];

                    return ItemCard(key: ValueKey(item.id!), item: item);
                  },
                  staggeredTileBuilder: (_) =>
                      const StaggeredTile.count(1, 1.5),
                );
              },
            );
          }

          if (state is FetchHomeAllItemsFail) {
            return const SizedBox.shrink();
          }

          return SizedBox(
            height: 428,
            child: GridView.builder(
              itemCount: 4,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: .7,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemBuilder: (_, _) {
                return const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomShimmer(height: 147, width: 250, borderRadius: 10),
                    CustomShimmer(
                      height: 15,
                      width: 90,
                      margin: EdgeInsetsDirectional.only(top: 8),
                    ),
                    CustomShimmer(
                      height: 14,
                      width: 230,
                      margin: EdgeInsetsDirectional.only(top: 8),
                    ),
                    CustomShimmer(
                      height: 14,
                      width: 200,
                      margin: EdgeInsetsDirectional.only(top: 8),
                    ),
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }
}

class _ListingsHeader extends StatelessWidget {
  const _ListingsHeader();

  @override
  Widget build(BuildContext context) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 6),
        child: Row(
          children: [
            Expanded(
              child: CustomText(
                'listings'.translate(context),
                fontSize: context.font.large,
                fontWeight: FontWeight.w600,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                foregroundColor: context.color.textDefaultColor,
              ),
              onPressed: () {
                Navigator.of(context).pushNamed(
                  Routes.itemsList,
                  arguments: AllItemsMetaData(
                    title: 'listings'.translate(context),
                  ),
                );
              },
              child: Text('viewAll'.translate(context)),
            ),
          ],
        ),
      ),
    );
  }
}
