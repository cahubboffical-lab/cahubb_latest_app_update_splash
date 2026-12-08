import 'dart:convert';
import 'dart:developer';
import 'dart:io';

import 'package:dotted_border/dotted_border.dart';
import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/cubits/currency/fetch_currencies_cubit.dart';
import 'package:eClassify/data/cubits/custom_field/fetch_custom_fields_cubit.dart';
import 'package:eClassify/data/cubits/system/fetch_system_settings_cubit.dart';
import 'package:eClassify/data/model/category_model.dart';
import 'package:eClassify/data/model/currency.dart';
import 'package:eClassify/data/model/item/item_model.dart';
import 'package:eClassify/data/model/system_settings_model.dart';
import 'package:eClassify/ui/screens/item/add_item_screen/select_category.dart';
import 'package:eClassify/ui/screens/item/add_item_screen/widgets/image_adapter.dart';
import 'package:eClassify/ui/screens/widgets/blurred_dialog_box.dart';
import 'package:eClassify/ui/screens/widgets/custom_text_form_field.dart';
import 'package:eClassify/ui/screens/widgets/dynamic_field.dart';
import 'package:eClassify/ui/screens/widgets/phone_input.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/utils/cloud_state/cloud_state.dart';
import 'package:eClassify/utils/constant.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/helper_utils.dart';
import 'package:eClassify/utils/hive_utils.dart';
import 'package:eClassify/utils/image_picker.dart';
import 'package:eClassify/utils/log.dart';
import 'package:eClassify/utils/slug_formatter.dart';
import 'package:eClassify/utils/ui_utils.dart';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

class AddItemDetails extends StatefulWidget {
  final List<CategoryModel>? breadCrumbItems;
  final bool? isEdit;

  const AddItemDetails({super.key, this.breadCrumbItems, required this.isEdit});

  static Route route(RouteSettings settings) {
    Map<String, dynamic>? arguments =
        settings.arguments as Map<String, dynamic>?;
    return MaterialPageRoute(
      builder: (context) {
        return BlocProvider(
          create: (context) => FetchCustomFieldsCubit(),
          child: AddItemDetails(
            breadCrumbItems: arguments?['breadCrumbItems'],
            isEdit: arguments?['isEdit'],
          ),
        );
      },
    );
  }

  @override
  CloudState<AddItemDetails> createState() => _AddItemDetailsState();
}

class _AddItemDetailsState extends CloudState<AddItemDetails>
    with TickerProviderStateMixin {
  static const int _maxItemImages = 15;

  final PickImage itemImagePicker = PickImage();
  String titleImageURL = "";
  List<dynamic> mixedItemImageList = [];
  List<int> deleteItemImageList = [];
  late final GlobalKey<FormState> _formKey;

  // Shared fields
  final TextEditingController adSlugController = TextEditingController();
  final TextEditingController adPriceController = TextEditingController();
  final TextEditingController adAdditionalDetailsController =
      TextEditingController();

  File? _selectedVideoFile;

  final TextEditingController minSalaryController = TextEditingController();
  final TextEditingController maxSalaryController = TextEditingController();
  final PhoneInputController phoneInputController = PhoneInputController();

  // Language-specific fields
  Map<String, TextEditingController> adTitleControllers = {};
  Map<String, TextEditingController> adDescriptionControllers = {};

  int selectedLangIndex = 0;
  List languages = [];
  String defaultLangCode = '';
  TabController? _tabController;

  late List selectedCategoryList;
  ItemModel? item;

  // Flag to ensure translations are only populated once
  bool _translationsPopulated = false;

  final ValueNotifier<bool> _isValid = ValueNotifier(false);

  // Currency selection
  Currency? selectedCurrency;

  @override
  void initState() {
    super.initState();
    _formKey = GlobalKey<FormState>();
    AbstractField.fieldsData.clear();
    AbstractField.files.clear();
    if (widget.isEdit ?? false) {
      item = getCloudData('edit_request') as ItemModel;
      clearCloudData("item_details");
      clearCloudData("with_more_details");
      context.read<FetchCustomFieldsCubit>().fetchCustomFields(
        categoryIds: item!.allCategoryIds!,
      );

      // Set default language values
      adTitleControllers[defaultLangCode] = TextEditingController(
        text: item?.translatedName ?? "",
      );

      adSlugController.text = item?.slug ?? "";
      adDescriptionControllers[defaultLangCode] = TextEditingController(
        text: item?.translatedDescription ?? "",
      );

      // Store translations for later population when languages are available
      print("item?.translations***${item?.translations}");
      if (item?.translations != null) {
        // Store the translations data to populate later
        addCloudData("item_translations", item!.translations);
      }

      adPriceController.text = item?.price?.toString() ?? "";
      minSalaryController.text = item?.minSalary != null
          ? item?.minSalary.toString() ?? ""
          : "";
      maxSalaryController.text = item?.maxSalary != null
          ? item?.maxSalary.toString() ?? ""
          : "";

      // Set currency from item if available (for edit mode)
      // Note: This assumes the item model will have currency_id in future
      // For now, we'll use the default selected currency
      phoneInputController.phoneNumber = item?.contact;
      phoneInputController.regionCode = item?.regionCode;
      adAdditionalDetailsController.text = item?.videoLink ?? "";
      titleImageURL = item?.image ?? "";
      List<String?>? list = item?.galleryImages?.map((e) => e.image).toList();
      mixedItemImageList.addAll([
        if (titleImageURL.isNotEmpty) titleImageURL,
        ...list ?? [],
      ]);

      Log.debug('${item?.currency}');

      selectedCurrency = item?.currency;

      setState(() {});
    } else {
      List<int> ids = widget.breadCrumbItems!.map((item) => item.id!).toList();
      context.read<FetchCustomFieldsCubit>().fetchCustomFields(
        categoryIds: ids.join(','),
      );
      selectedCategoryList = ids;
      final user = HiveUtils.getUserDetails();
      phoneInputController.phoneNumber = user.mobile;
      phoneInputController.phoneCode = user.countryCode;
      phoneInputController.regionCode = user.regionCode;

      // Controllers are initialized from system language list in build().
    }

    // --- Slug auto-generation logic ---
    // Will be set up in build() after languages are loaded

    itemImagePicker.listener((images) {
      try {
        mixedItemImageList.addAll(List<dynamic>.from(images));
      } catch (e) {}

      setState(() {});
    });

    // WidgetsBinding.instance.addPostFrameCallback((_) {
    //   _isValid.value = _formKey.currentState?.validate() ?? false;
    // });
  }

  @override
  void dispose() {
    adSlugController.dispose();
    adPriceController.dispose();
    adAdditionalDetailsController.dispose();
    minSalaryController.dispose();
    maxSalaryController.dispose();
    _tabController?.dispose();
    _isValid.dispose();
    itemImagePicker.dispose();

    for (final controller in [
      ...adDescriptionControllers.values,
      ...adTitleControllers.values,
    ]) {
      controller.dispose();
    }

    super.dispose();
  }

  String generateSlug(String title) {
    // force lowercase
    String slug = title.toLowerCase();

    // replace anything that is NOT english letters a-z or digits 0-9 with "-"
    slug = slug.replaceAll(RegExp(r'[^a-z0-9]+'), '-');

    // trim leading/trailing "-"
    slug = slug.replaceAll(RegExp(r'^-+|-+$'), '');

    return slug;
  }

  File? get _mainImageFile {
    if (mixedItemImageList.isEmpty) return null;
    final firstImage = mixedItemImageList.first;
    return firstImage is File ? firstImage : null;
  }

  List<File> get _galleryImageFiles {
    return mixedItemImageList
        .skip(_mainImageFile == null ? 0 : 1)
        .whereType<File>()
        .toList();
  }

  String _buildTranslationsJson() {
    // Keep payload consistent whether custom fields screen is opened or skipped.
    Map<String, Map<String, String>> translations = {};

    for (final lang in languages) {
      if (lang is! Map) continue;

      final langIdValue = lang['id'];
      final langCodeValue = lang['code'];
      if (langIdValue == null || langCodeValue == null) continue;

      final langId = langIdValue.toString();
      final langCode = langCodeValue.toString();

      if (langCode == defaultLangCode) continue;

      final name = adTitleControllers[langCode]?.text.trim() ?? '';
      final description = adDescriptionControllers[langCode]?.text.trim() ?? '';

      final langTranslations = <String, String>{};
      if (name.isNotEmpty) {
        langTranslations['name'] = name;
      }
      if (description.isNotEmpty) {
        langTranslations['description'] = description;
      }

      if (langTranslations.isNotEmpty) {
        translations[langId] = langTranslations;
      }
    }

    return json.encode(translations);
  }

  bool isJobCategory() {
    return (widget.isEdit ?? false) && item!.category!.isJobCategory == 1 ||
        widget.breadCrumbItems != null &&
            widget.breadCrumbItems!.isNotEmpty &&
            widget.breadCrumbItems![0].isJobCategory == 1;
  }

  bool isPriceOptional() {
    return (widget.isEdit ?? false) && item!.category!.priceOptional == 1 ||
        widget.breadCrumbItems != null &&
            widget.breadCrumbItems!.isNotEmpty &&
            widget.breadCrumbItems![0].priceOptional == 1;
  }

  @override
  Widget build(BuildContext context) {
    languages =
        context.read<FetchSystemSettingsCubit>().getSetting(
              SystemSetting.language,
            )
            as List? ??
        [];
    // Set defaultLangCode from system settings
    defaultLangCode = context.read<FetchSystemSettingsCubit>().getSetting(
      SystemSetting.defaultLanguage,
    );

    // Ensure default language is first in the list (case-insensitive)
    if (languages.isNotEmpty &&
        (languages[0]['code']?.toString().toLowerCase() ?? '') !=
            (defaultLangCode.toLowerCase())) {
      final defIndex = languages.indexWhere(
        (l) =>
            (l['code']?.toString().toLowerCase() ?? '') ==
            defaultLangCode.toLowerCase(),
      );
      if (defIndex > 0) {
        final defLang = languages.removeAt(defIndex);
        languages.insert(0, defLang);
      }
    }
    if (languages.isEmpty) {
      return Center(child: Text('No languages available'));
    }
    _tabController ??= TabController(
      length: languages.length,
      vsync: this,
      initialIndex: 0,
    );
    // Initialize controllers for each language
    for (var lang in languages) {
      adTitleControllers[lang['code']] ??= TextEditingController();
      adDescriptionControllers[lang['code']] ??= TextEditingController();
    }

    // Populate translations if in edit mode and not yet populated
    if ((widget.isEdit ?? false) && !_translationsPopulated) {
      if (item?.translations != null &&
          (item!.translations as List).isNotEmpty) {
        for (var lang in languages) {
          final langCode = lang['code'];
          final langId = lang['id'];
          var translation = (item!.translations as List).firstWhere(
            (t) => t is Map<String, dynamic> && t['language_id'] == langId,
            orElse: () => null,
          );
          if (translation != null && translation is Map<String, dynamic>) {
            adTitleControllers[langCode]?.text =
                translation['name'] ?? (item?.translatedName ?? "");
            adDescriptionControllers[langCode]?.text =
                translation['description'] ??
                (item?.translatedDescription ?? "");
          } else {
            // Fallback to default
            adTitleControllers[langCode]?.text = item?.name ?? "";
            adDescriptionControllers[langCode]?.text = item?.description ?? "";
          }
        }
        _translationsPopulated = true;
      } else {
        // If translations is blank, fill all with default, but ensure default language is always set
        for (var lang in languages) {
          final langCode = lang['code'];
          if (langCode == defaultLangCode) {
            adTitleControllers[langCode]?.text = item?.translatedName ?? "";
            adDescriptionControllers[langCode]?.text =
                item?.translatedDescription ?? "";
          } else {
            adTitleControllers[langCode]?.text = "";
            adDescriptionControllers[langCode]?.text = "";
          }
        }
        _translationsPopulated = true;
      }
    }

    String selectedLangCode = languages[selectedLangIndex]['code'];
    bool isDefault = selectedLangCode == defaultLangCode;

    return AnnotatedSafeArea(
      isAnnotated: true,
      child: PopScope(
        canPop: true,
        onPopInvokedWithResult: (didPop, result) {
          return;
        },
        child: Scaffold(
          appBar: UiUtils.buildAppBar(
            context,
            showBackButton: true,
            title: "AdDetails".translate(context),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (languages.length > 1)
                Container(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: soldOutButtonColor,
                          size: 22,
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: ValueListenableBuilder(
                            valueListenable: _isValid,
                            builder: (context, value, child) {
                              return CustomText(
                                (value
                                        ? "allRequiredDefaultLangFilled"
                                        : "pleaseFillDefaultLangRequiredMsg")
                                    .translate(context),
                                color: soldOutButtonColor,
                                fontSize: context.font.normal,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Container(
                color: Colors.transparent,
                child: UiUtils.buildButton(
                  context,
                  outerPadding: EdgeInsets.fromLTRB(20, 0, 20, 10),
                  onPressed: () {
                    adSlugController.text = adSlugController.text.replaceAll(
                      RegExp(r'^-+|-+$'),
                      '',
                    );
                    _isValid.value = _formKey.currentState?.validate() ?? false;
                    if (_isValid.value) {
                      final mainImage = _mainImageFile;
                      final galleryImages = _galleryImageFiles;

                      final translationsJson = _buildTranslationsJson();

                      if (mixedItemImageList.isEmpty) {
                        UiUtils.showBlurredDialoge(
                          context,
                          dialoge: BlurredDialogBox(
                            title: "imageRequired".translate(context),
                            content: CustomText(
                              "selectImageYourItem".translate(context),
                            ),
                          ),
                        );
                        return;
                      }
                      addCloudData("item_details", {
                        "name": adTitleControllers[defaultLangCode]!.text,
                        "slug": adSlugController.text,
                        "description":
                            adDescriptionControllers[defaultLangCode]!.text,
                        if (widget.isEdit != true)
                          "category_id": selectedCategoryList.last,
                        if (widget.isEdit ?? false) "id": item?.id,
                        "price": adPriceController.text,
                        "currency_id": selectedCurrency?.id ?? 1,
                        "contact": phoneInputController.phoneNumber,
                        "region_code": phoneInputController.regionCode,
                        "video_link": adAdditionalDetailsController.text,
                        if (_selectedVideoFile != null)
                          "_video_file_path": _selectedVideoFile!.path,
                        if (widget.isEdit ?? false)
                          "delete_item_image_id": deleteItemImageList.join(','),
                        "all_category_ids": (widget.isEdit ?? false)
                            ? item!.allCategoryIds
                            : selectedCategoryList.join(','),
                        if (isJobCategory())
                          "min_salary": minSalaryController.text,
                        if (isJobCategory())
                          "max_salary": maxSalaryController.text,
                        "translations": translationsJson,
                      });

                      screenStack++;
                      if (context.read<FetchCustomFieldsCubit>().isEmpty()!) {
                        addDataToCloud("with_more_details");

                        Navigator.pushNamed(
                          context,
                          Routes.confirmLocationScreen,
                          arguments: {
                            "isEdit": widget.isEdit,
                            "mainImage": mainImage,
                            "otherImage": galleryImages,
                          },
                        );
                      } else {
                        Navigator.pushNamed(
                          context,
                          Routes.addMoreDetailsScreen,
                          arguments: {
                            "context": context,
                            "isEdit": widget.isEdit == true,
                            "mainImage": mainImage,
                            "otherImage": galleryImages,
                          },
                        ).then((value) {
                          screenStack--;
                        });
                      }
                    }
                  },
                  height: 48,
                  fontSize: context.font.large,
                  buttonTitle: "next".translate(context),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(18.0),
            physics: const BouncingScrollPhysics(),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (languages.length > 1)
                    TabBar(
                      controller: _tabController,
                      isScrollable: true,
                      labelColor: context.color.territoryColor,
                      unselectedLabelColor: context.color.textColorDark
                          .withValues(alpha: 0.5),
                      indicatorColor: context.color.territoryColor,
                      indicatorWeight: 3,
                      indicatorSize: TabBarIndicatorSize.label,
                      tabAlignment: TabAlignment.start,
                      onTap: (index) {
                        if (selectedLangIndex == index) {
                          _isValid.value =
                              _formKey.currentState?.validate() ?? true;
                          return;
                        }
                        // Only validate when leaving the default language tab (index 0)
                        if (selectedLangIndex == 0 && index != 0) {
                          _isValid.value =
                              _formKey.currentState?.validate() ?? false;
                          // Prevent tab change if not valid
                          if (!_isValid.value) {
                            _tabController?.animateTo(selectedLangIndex);
                            return;
                          }
                        }
                        setState(() {
                          selectedLangIndex = index;
                          _formKey.currentState?.reset();
                        });
                      },
                      tabs: languages.map((lang) {
                        final isDef = lang['code'] == defaultLangCode;
                        return Tab(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            spacing: 4,
                            children: [
                              Text(lang['name']),
                              ValueListenableBuilder(
                                valueListenable: _isValid,
                                builder: (context, value, child) {
                                  return value && isDef
                                      ? child!
                                      : const SizedBox.shrink();
                                },
                                child: Icon(
                                  Icons.check_box_rounded,
                                  color: context.color.territoryColor,
                                  size: 18,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  SizedBox(height: 18),
                  CustomText(
                    "youAreAlmostThere".translate(context),
                    fontSize: context.font.large,
                    fontWeight: FontWeight.w600,
                    color: context.color.textColorDark,
                  ),
                  SizedBox(height: 16),
                  if (widget.breadCrumbItems != null)
                    SizedBox(
                      height: 20,
                      width: context.screenWidth,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: ListView.builder(
                          shrinkWrap: true,
                          scrollDirection: Axis.horizontal,
                          physics: const NeverScrollableScrollPhysics(),
                          itemBuilder: (context, index) {
                            bool isNotLast =
                                (widget.breadCrumbItems!.length - 1) != index;
                            return Row(
                              children: [
                                InkWell(
                                  onTap: () {
                                    _onBreadCrumbItemTap(index);
                                  },
                                  child: CustomText(
                                    widget.breadCrumbItems![index].name!,
                                    color: isNotLast
                                        ? context.color.textColorDark
                                        : context.color.territoryColor,
                                    firstUpperCaseWidget: true,
                                  ),
                                ),
                                if (index < widget.breadCrumbItems!.length - 1)
                                  CustomText(
                                    " > ",
                                    color: context.color.territoryColor,
                                  ),
                              ],
                            );
                          },
                          itemCount: widget.breadCrumbItems!.length,
                        ),
                      ),
                    ),
                  SizedBox(height: 18),
                  CustomText(
                    isDefault
                        ? "adTitle".translate(context)
                        : "${'adTitle'.translate(context)} (${languages[selectedLangIndex]['name']})",
                  ),
                  SizedBox(height: 10),
                  CustomTextFormField(
                    controller: adTitleControllers[selectedLangCode],
                    validator: isDefault
                        ? CustomTextFieldValidator.nullCheck
                        : null,
                    onChange: (value) {
                      adSlugController.text = generateSlug(value);
                    },
                    action: TextInputAction.next,
                    capitalization: TextCapitalization.sentences,
                    hintText: isDefault
                        ? "adTitleHere".translate(context)
                        : "${'adTitleHere'.translate(context)} (${languages[selectedLangIndex]['name']})",
                    hintTextStyle: TextStyle(
                      color: context.color.textDefaultColor.withValues(
                        alpha: 0.5,
                      ),
                      fontSize: context.font.normal,
                    ),
                  ),
                  SizedBox(height: 15),
                  CustomText(
                    isDefault
                        ? "descriptionLbl".translate(context)
                        : "${'descriptionLbl'.translate(context)} (${languages[selectedLangIndex]['name']})",
                  ),
                  SizedBox(height: 15),
                  CustomTextFormField(
                    controller: adDescriptionControllers[selectedLangCode],
                    validator: isDefault
                        ? CustomTextFieldValidator.nullCheck
                        : null,
                    action: TextInputAction.newline,
                    capitalization: TextCapitalization.sentences,
                    hintText: isDefault
                        ? "writeSomething".translate(context)
                        : "${'writeSomething'.translate(context)} (${languages[selectedLangIndex]['name']})",
                    maxLine: 100,
                    minLine: 6,
                    hintTextStyle: TextStyle(
                      color: context.color.textDefaultColor.withValues(
                        alpha: 0.5,
                      ),
                      fontSize: context.font.normal,
                    ),
                  ),
                  SizedBox(height: 10),
                  Row(
                    children: [
                      CustomText("pictures".translate(context)),
                      const SizedBox(width: 3),
                      CustomText(
                        "max15Images".translate(context),
                        fontStyle: FontStyle.italic,
                        fontSize: context.font.small,
                      ),
                    ],
                  ),
                  CustomText(
                    "firstImageMain".translate(context),
                    fontStyle: FontStyle.italic,
                    fontSize: context.font.small,
                    color: context.color.textLightColor.withValues(alpha: 0.4),
                  ),
                  // CustomText(
                  //   "maxSizePerImage".translate(context),
                  //   fontStyle: FontStyle.italic,
                  //   fontSize: context.font.small,
                  //   color: context.color.textLightColor.withValues(alpha: 0.4),
                  // ),
                  SizedBox(height: 10),
                  itemImagesListener(),
                  SizedBox(height: 10),
                  CustomText(
                    isJobCategory()
                        ? "salary".translate(context)
                        : "price".translate(context),
                  ),
                  SizedBox(height: 10),
                  isJobCategory()
                      ? buildSalaryRange()
                      : CustomTextFormField(
                          controller: adPriceController,
                          action: TextInputAction.next,
                          fixedPrefix: _buildCurrencyDropdown(context),
                          formaters: [
                            FilteringTextInputFormatter.allow(RegExp(r'^\d+')),
                          ],
                          keyboard: TextInputType.number,
                          validator: isPriceOptional()
                              ? null
                              : CustomTextFieldValidator.nullCheck,
                          hintText: "0",
                          hintTextStyle: TextStyle(
                            color: context.color.textDefaultColor.withValues(
                              alpha: 0.5,
                            ),
                            fontSize: context.font.normal,
                          ),
                        ),
                  SizedBox(height: 10),
                  CustomText("phoneNumber".translate(context)),
                  SizedBox(height: 10),
                  PhoneInput(controller: phoneInputController, required: false),
                  SizedBox(height: 10),
                  const SizedBox(height: 10),
                  CustomText("Video", fontWeight: FontWeight.w600),
                  const SizedBox(height: 10),
                  InkWell(
                    onTap: _pickVideoFromGallery,
                    borderRadius: BorderRadius.circular(10),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: context.color.textLightColor.withValues(
                            alpha: 0.20,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.video_library_outlined,
                            color: context.color.territoryColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: CustomText(
                              _selectedVideoFile == null
                                  ? ((widget.isEdit ?? false) &&
                                            adAdditionalDetailsController.text
                                                .trim()
                                                .isNotEmpty
                                        ? "Current video attached - tap to replace"
                                        : "Select video from gallery")
                                  : _selectedVideoFile!.path
                                        .split(Platform.pathSeparator)
                                        .last,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded),
                        ],
                      ),
                    ),
                  ),
                  if (_selectedVideoFile != null) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: context.color.secondaryColor,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: context.color.textLightColor.withValues(
                            alpha: 0.15,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: "Preview video",
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (_) => Dialog(
                                  backgroundColor: Colors.black,
                                  child: _LocalVideoPreview(
                                    file: _selectedVideoFile!,
                                  ),
                                ),
                              );
                            },
                            icon: Icon(
                              Icons.play_circle_fill_rounded,
                              size: 42,
                              color: context.color.territoryColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Expanded(
                            child: CustomText(
                              "Preview selected video",
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          IconButton(
                            tooltip: "Remove video",
                            onPressed: () {
                              setState(() {
                                _selectedVideoFile = null;
                              });
                            },
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 15),
                  CustomText(
                    "${"adSlug".translate(context)}\t(${"englishOnlyLbl".translate(context)})",
                  ),
                  SizedBox(height: 10),
                  CustomTextFormField(
                    controller: adSlugController,
                    formaters: [SlugFormatter()],
                    validator: CustomTextFieldValidator.slug,
                    action: TextInputAction.next,
                    hintText: "adSlugHere".translate(context),
                    hintTextStyle: TextStyle(
                      color: context.color.textDefaultColor.withValues(
                        alpha: 0.5,
                      ),
                      fontSize: context.font.normal,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _onBreadCrumbItemTap(int index) {
    int popTimes = (widget.breadCrumbItems!.length - 1) - index;
    int current = index;
    int length = widget.breadCrumbItems!.length;

    for (int i = length - 1; i >= current + 1; i--) {
      widget.breadCrumbItems!.removeAt(i);
    }

    for (int i = 0; i < popTimes; i++) {
      Navigator.pop(context);
    }
    setState(() {});
  }

  Future<void> _pickVideoFromGallery() async {
    try {
      final picked = await ImagePicker().pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 3),
      );

      if (picked == null) return;

      final file = File(picked.path);

      // Backend limit is 50 MB.
      final bytes = await file.length();
      if (bytes > 50 * 1024 * 1024) {
        if (mounted) {
          HelperUtils.showSnackBarMessage(
            context,
            "Video size must be 50 MB or less",
          );
        }
        return;
      }

      if (!mounted) return;

      setState(() {
        _selectedVideoFile = file;
      });
    } catch (e) {
      if (mounted) {
        HelperUtils.showSnackBarMessage(context, "Unable to select video");
      }
    }
  }

  Future<void> showImageSourceDialog(
    BuildContext context,
    Function(ImageSource) onSelected,
  ) async {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: CustomText('selectImageSource'.translate(context)),
          content: SingleChildScrollView(
            child: ListBody(
              children: <Widget>[
                GestureDetector(
                  child: CustomText('camera'.translate(context)),
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelected(ImageSource.camera);
                  },
                ),
                Padding(padding: EdgeInsets.all(8.0)),
                GestureDetector(
                  child: CustomText('gallery'.translate(context)),
                  onTap: () {
                    Navigator.of(context).pop();
                    onSelected(ImageSource.gallery);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget itemImagesListener() {
    return itemImagePicker.listenChangesInUI((context, files) {
      Widget current = Container();

      current = Wrap(
        children: List.generate(mixedItemImageList.length, (index) {
          final image = mixedItemImageList[index];
          return Stack(
            children: [
              GestureDetector(
                onTap: () {
                  HelperUtils.unfocus();
                  if (image is String) {
                    UiUtils.showFullScreenImage(
                      context,
                      provider: NetworkImage(image),
                    );
                  } else {
                    UiUtils.showFullScreenImage(
                      context,
                      provider: FileImage(image),
                    );
                  }
                },
                child: Container(
                  width: 100,
                  height: 100,
                  margin: const EdgeInsets.all(5),
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: ImageAdapter(image: image),
                ),
              ),
              if (index == 0)
                PositionedDirectional(
                  start: 10,
                  bottom: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: context.color.territoryColor,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: CustomText(
                      "mainPicture".translate(context),
                      color: Colors.white,
                      fontSize: context.font.small,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              closeButton(context, () {
                if (image is String) {
                  final matchingIndex =
                      item?.galleryImages?.indexWhere(
                        (galleryImage) => galleryImage.image == image,
                      ) ??
                      -1;

                  if (matchingIndex != -1) {
                    deleteItemImageList.add(
                      item!.galleryImages![matchingIndex].id!,
                    );

                    setState(() {});
                  } else {}
                }

                if (image == titleImageURL) {
                  titleImageURL = "";
                }
                mixedItemImageList.removeAt(index);
                setState(() {});
              }),
            ],
          );
        }),
      );

      return Wrap(
        runAlignment: WrapAlignment.start,
        children: [
          if ((files == null || files.isEmpty) && mixedItemImageList.isEmpty)
            DottedBorder(
              color: context.color.textLightColor,
              borderType: BorderType.RRect,
              radius: const Radius.circular(12),
              child: GestureDetector(
                onTap: () {
                  showImageSourceDialog(context, (source) {
                    itemImagePicker.pick(
                      pickMultiple: source == ImageSource.gallery,
                      context: context,
                      imageLimit: _maxItemImages,
                      maxLength: mixedItemImageList.length,
                      source: source,
                    );
                  });
                },
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  alignment: AlignmentDirectional.center,
                  height: 48,
                  child: CustomText(
                    "addPictures".translate(context),
                    color: context.color.textDefaultColor,
                    fontSize: context.font.normal,
                  ),
                ),
              ),
            ),
          current,
          if (mixedItemImageList.length < _maxItemImages)
            if (files != null && files.isNotEmpty ||
                mixedItemImageList.isNotEmpty)
              uploadPhotoCard(
                context,
                onTap: () {
                  showImageSourceDialog(context, (source) {
                    itemImagePicker.pick(
                      pickMultiple: source == ImageSource.gallery,
                      context: context,
                      imageLimit: _maxItemImages,
                      maxLength: mixedItemImageList.length,
                      source: source,
                    );
                  });
                },
              ),
        ],
      );
    });
  }

  Widget closeButton(BuildContext context, Function onTap) {
    return PositionedDirectional(
      top: 6,
      end: 6,
      child: GestureDetector(
        onTap: () {
          onTap.call();
        },
        child: Container(
          decoration: BoxDecoration(
            color: context.color.primaryColor.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: EdgeInsets.all(4.0),
            child: Icon(
              Icons.close,
              size: 24,
              color: context.color.textDefaultColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget uploadPhotoCard(BuildContext context, {required Function onTap}) {
    return GestureDetector(
      onTap: () {
        onTap.call();
      },
      child: Container(
        width: 100,
        height: 100,
        margin: const EdgeInsets.all(5),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(10)),
        child: DottedBorder(
          color: context.color.textColorDark.withValues(alpha: 0.5),
          borderType: BorderType.RRect,
          radius: const Radius.circular(10),
          child: Container(
            alignment: AlignmentDirectional.center,
            child: CustomText("uploadPhoto".translate(context)),
          ),
        ),
      ),
    );
  }

  Widget _buildCurrencyDropdown(BuildContext context) {
    return BlocBuilder<FetchCurrenciesCubit, FetchCurrenciesState>(
      builder: (context, state) {
        if (state is FetchCurrenciesSuccess) {
          final currencies = state.currencies;
          if (currencies.isEmpty) {
            return ConstrainedBox(
              constraints: BoxConstraints.tight(Size.square(24)),
              child: Center(
                child: CustomText(
                  Constant.currencySymbol,
                  fontSize: context.font.large,
                  color: context.color.textDefaultColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            );
          }
          log('${selectedCurrency}');
          // Ensure selectedCurrency is set
          if (selectedCurrency == null) {
            log('${currencies}');
            selectedCurrency = context
                .read<FetchCurrenciesCubit>()
                .getSelectedCurrency();
          }

          return GestureDetector(
            onTap: () {
              _showCurrencyPicker(context, currencies);
            },
            child: Container(
              constraints: BoxConstraints(minWidth: 60),
              padding: EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CustomText(
                    selectedCurrency?.symbol ?? Constant.currencySymbol,
                    fontSize: context.font.large,
                    color: context.color.textDefaultColor,
                    fontWeight: FontWeight.bold,
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_drop_down,
                    size: 20,
                    color: context.color.textDefaultColor,
                  ),
                ],
              ),
            ),
          );
        } else if (state is FetchCurrenciesInProgress) {
          return ConstrainedBox(
            constraints: BoxConstraints.tight(Size.square(24)),
            child: Center(
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: context.color.textDefaultColor,
                ),
              ),
            ),
          );
        } else {
          // Fallback to default currency symbol
          return ConstrainedBox(
            constraints: BoxConstraints.tight(Size.square(24)),
            child: Center(
              child: CustomText(
                Constant.currencySymbol,
                fontSize: context.font.large,
                color: context.color.textDefaultColor,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }
      },
    );
  }

  void _showCurrencyPicker(BuildContext context, List<Currency> currencies) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Container(
        padding: EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CustomText(
              "Select Currency",
              fontSize: context.font.large,
              fontWeight: FontWeight.bold,
            ),
            SizedBox(height: 16),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: currencies.length,
                itemBuilder: (context, index) {
                  final currency = currencies[index];
                  final isSelected = selectedCurrency?.id == currency.id;
                  return ListTile(
                    title: CustomText('${currency.code} (${currency.symbol})'),
                    trailing: isSelected
                        ? Icon(Icons.check, color: context.color.territoryColor)
                        : null,
                    onTap: () {
                      setState(() {
                        selectedCurrency = currency;
                      });
                      Navigator.pop(context);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildSalaryRange() {
    String? rangeChecker() {
      final min = int.tryParse(minSalaryController.text);
      final max = int.tryParse(maxSalaryController.text);

      if (min == null || max == null) return null;

      if (min < max) {
        return null;
      } else {
        return "invalidRange".translate(context);
      }
    }

    return Row(
      children: <Widget>[
        Expanded(
          child: CustomTextFormField(
            controller: minSalaryController,
            action: TextInputAction.next,
            fixedPrefix: _buildCurrencyDropdown(context),
            formaters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+'))],
            validatorFunction: (value) => rangeChecker(),
            keyboard: TextInputType.number,
            hintText: "minLbl".translate(context),
            hintTextStyle: TextStyle(
              color: context.color.textDefaultColor.withValues(alpha: 0.5),
              fontSize: context.font.normal,
            ),
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: CustomTextFormField(
            controller: maxSalaryController,
            action: TextInputAction.next,
            fixedPrefix: _buildCurrencyDropdown(context),
            validatorFunction: (value) => rangeChecker(),
            formaters: [FilteringTextInputFormatter.allow(RegExp(r'^\d+'))],
            keyboard: TextInputType.number,
            hintText: "maxLbl".translate(context),
            hintTextStyle: TextStyle(
              color: context.color.textDefaultColor.withValues(alpha: 0.5),
              fontSize: context.font.normal,
            ),
          ),
        ),
      ],
    );
  }

  void addDataToCloud(String key) {
    addCloudData(key, {
      "name": adTitleControllers[defaultLangCode]!.text,
      "slug": adSlugController.text,
      "description": adDescriptionControllers[defaultLangCode]!.text,
      if (widget.isEdit != true) "category_id": selectedCategoryList.last,
      if (widget.isEdit ?? false) "id": item?.id,
      "price": adPriceController.text,
      "currency_id": selectedCurrency?.id ?? 1,
      "contact": phoneInputController.phoneNumber,
      "region_code": phoneInputController.regionCode,
      "video_link": adAdditionalDetailsController.text,
      if (_selectedVideoFile != null)
        "_video_file_path": _selectedVideoFile!.path,
      if (widget.isEdit ?? false)
        "delete_item_image_id": deleteItemImageList.join(','),
      "all_category_ids": (widget.isEdit ?? false)
          ? item!.allCategoryIds
          : selectedCategoryList.join(','),
      if (isJobCategory()) "min_salary": minSalaryController.text,
      if (isJobCategory()) "max_salary": maxSalaryController.text,
      "translations": _buildTranslationsJson(),
    });
  }
}

class _LocalVideoPreview extends StatefulWidget {
  const _LocalVideoPreview({required this.file});

  final File file;

  @override
  State<_LocalVideoPreview> createState() => _LocalVideoPreviewState();
}

class _LocalVideoPreviewState extends State<_LocalVideoPreview> {
  late final VideoPlayerController _controller;

  @override
  void initState() {
    super.initState();
    _controller = VideoPlayerController.file(widget.file)
      ..initialize().then((_) {
        if (!mounted) return;
        setState(() {});
        _controller.play();
      });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_controller.value.isInitialized) {
      return const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    return AspectRatio(
      aspectRatio: _controller.value.aspectRatio == 0
          ? 16 / 9
          : _controller.value.aspectRatio,
      child: Stack(
        alignment: Alignment.center,
        children: [
          VideoPlayer(_controller),
          IconButton(
            onPressed: () {
              setState(() {
                if (_controller.value.isPlaying) {
                  _controller.pause();
                } else {
                  _controller.play();
                }
              });
            },
            iconSize: 54,
            color: Colors.white,
            icon: Icon(
              _controller.value.isPlaying
                  ? Icons.pause_circle_filled
                  : Icons.play_circle_fill,
            ),
          ),
        ],
      ),
    );
  }
}
