import 'dart:developer';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:eClassify/data/model/data_output.dart';
import 'package:eClassify/data/model/item/item_filter.dart';
import 'package:eClassify/data/model/item/item_list.dart';
import 'package:eClassify/data/model/item/item_model.dart';
import 'package:eClassify/data/model/location/leaf_location.dart';
import 'package:eClassify/utils/api.dart';
import 'package:eClassify/utils/json_helper.dart';
import 'package:eClassify/utils/log.dart';
import 'package:path/path.dart' as path;

class ItemRepository {
  factory ItemRepository() => _instance;

  ItemRepository._internal();

  static final ItemRepository _instance = ItemRepository._internal();

  Future<ItemModel> createItem(
    Map<String, dynamic> itemDetails,
    File mainImage,
    List<File>? otherImages,
  ) async {
    try {
      Map<String, dynamic> parameters = {};
      parameters.addAll(itemDetails);

      MultipartFile image = await MultipartFile.fromFile(
        mainImage.path,
        filename: path.basename(mainImage.path),
      );

      if (otherImages != null && otherImages.isNotEmpty) {
        List<Future<MultipartFile>> futures = otherImages.map((imageFile) {
          return MultipartFile.fromFile(
            imageFile.path,
            filename: path.basename(imageFile.path),
          );
        }).toList();

        List<MultipartFile> galleryImages = await Future.wait(futures);

        if (galleryImages.isNotEmpty) {
          parameters["gallery_images"] = galleryImages;
        }
      }

      parameters.addAll({Api.image: image, Api.showOnlyToPremium: 1});

      Map<String, dynamic> response = await Api.post(
        url: Api.addItemApi,
        parameter: parameters,
      );

      return ItemModel.fromJson(response['data'][0]);
    } catch (e) {
      rethrow;
    }
  }

  Future<DataOutput<ItemModel>> fetchMyFeaturedItems({int? page}) async {
    try {
      Map<String, dynamic> parameters = {
        Api.status: "featured",
        Api.page: page,
      };

      Map<String, dynamic> response = await Api.get(
        url: Api.getMyItemApi,
        queryParameters: parameters,
      );
      List<ItemModel> itemList = (response['data']['data'] as List)
          .map((element) => ItemModel.fromJson(element))
          .toList();

      return DataOutput(
        total: response['data']['total'] ?? 0,
        modelList: itemList,
      );
    } catch (e) {
      rethrow;
    }
  }

  Future<DataOutput<ItemModel>> fetchMyItems({
    String? getItemsWithStatus,
    int? page,
  }) async {
    try {
      Map<String, dynamic> parameters = {
        if (getItemsWithStatus != null) Api.status: getItemsWithStatus,
        if (page != null) Api.page: page,
      };

      if (parameters[Api.status] == "") parameters.remove(Api.status);
      Map<String, dynamic> response = await Api.get(
        url: Api.getMyItemApi,
        queryParameters: parameters,
      );
      List<ItemModel> itemList = (response['data']['data'] as List)
          .map((element) => ItemModel.fromJson(element))
          .toList();

      return DataOutput(
        total: response['data']['total'] ?? 0,
        modelList: itemList,
      );
    } catch (e, st) {
      Log.error(e.toString(), e, st);
      rethrow;
    }
  }

  Future<DataOutput<ItemModel>> fetchItemFromItemId(int id) async {
    Map<String, dynamic> parameters = {Api.id: id};

    Map<String, dynamic> response = await Api.get(
      url: Api.getItemApi,
      queryParameters: parameters,
    );

    List<ItemModel> modelList = (response['data']['data'] as List)
        .map((e) => ItemModel.fromJson(e))
        .toList();

    return DataOutput(total: modelList.length, modelList: modelList);
  }

  Future<DataOutput<ItemModel>> fetchItemFromItemSlug(String slug) async {
    Map<String, dynamic> parameters = {Api.slug: slug};

    Map<String, dynamic> response = await Api.get(
      url: Api.getItemApi,
      queryParameters: parameters,
    );

    List<ItemModel> modelList = (response['data']['data'] as List)
        .map((e) => ItemModel.fromJson(e))
        .toList();

    return DataOutput(total: modelList.length, modelList: modelList);
  }

  Future<DataOutput<ItemModel>> fetchItemsByCategorySlug({
    required String categorySlug,
    int page = 1,
    int? limit,
    String? search,
  }) async {
    final response = await Api.get(
      url: Api.getItemApi,
      queryParameters: {
        'category_slug': categorySlug,
        Api.page: page,
        if (limit != null) 'limit': limit,
        if (search != null && search.trim().isNotEmpty) Api.search: search,
      },
    );

    final items = (response['data']['data'] as List)
        .map((element) => ItemModel.fromJson(element))
        .toList();

    return DataOutput(
      total: response['data']['total'] ?? items.length,
      modelList: items,
      page: response['data']['current_page'] as int?,
    );
  }

  Future<Map> changeMyItemStatus({
    required int itemId,
    required String status,
    int? userId,
  }) async {
    Map response = await Api.post(
      url: Api.updateItemStatusApi,
      parameter: {
        Api.status: status,
        Api.itemId: itemId,
        if (userId != null) Api.soldTo: userId,
      },
    );
    return response;
  }

  Future<Map> createFeaturedAds({required int itemId}) async {
    Map response = await Api.post(
      url: Api.makeItemFeaturedApi,
      parameter: {Api.itemId: itemId},
    );
    return response;
  }

  Future<DataOutput<ItemModel>> fetchItemFromCatId({
    required int categoryId,
    required int page,
    LeafLocation? location,
    String? search,
    String? sortBy,
    ItemFilter? filter,
  }) async {
    Map<String, dynamic> parameters = {
      Api.categoryId: categoryId,
      Api.page: page,
    };

    if (filter != null) {
      parameters.addAll(filter.toJson);

      if (filter.customFields != null) {
        filter.customFields!.forEach((key, value) {
          if (value is List) {
            parameters[key] = value.map((v) => v.toString()).join(',');
          } else {
            parameters[key] = value.toString();
          }
        });
      }
    } else if (location != null) {
      parameters.addAll(location.toApiJson());
    }

    if (search != null) {
      parameters[Api.search] = search;
    }

    if (sortBy != null) {
      parameters[Api.sortBy] = sortBy;
    }

    Map<String, dynamic> response = await Api.get(
      url: Api.getItemApi,
      queryParameters: parameters,
    );

    List<ItemModel> items = (response['data']['data'] as List)
        .map((e) => ItemModel.fromJson(e))
        .toList();

    return DataOutput(total: response['data']['total'] ?? 0, modelList: items);
  }

  Future<DataOutput<ItemModel>> fetchPopularItems({
    required String sortBy,
    required int page,
    required LeafLocation? location,
  }) async {
    Map<String, dynamic> parameters = {
      Api.sortBy: sortBy,
      Api.page: page,
      ...?location?.toApiJson(),
    };

    Map<String, dynamic> response = await Api.get(
      url: Api.getItemApi,
      queryParameters: parameters,
    );

    List<ItemModel> items = (response['data']['data'] as List)
        .map((e) => ItemModel.fromJson(e))
        .toList();

    return DataOutput(total: response['data']['total'] ?? 0, modelList: items);
  }

  Future<ItemModel> editItem(
    Map<String, dynamic> itemDetails,
    File? mainImage,
    List<File>? otherImages,
  ) async {
    Map<String, dynamic> parameters = {};
    parameters.addAll(itemDetails);

    final videoFilePath = parameters.remove("_video_file_path")?.toString();

    if (videoFilePath != null && videoFilePath.trim().isNotEmpty) {
      parameters["video"] = await MultipartFile.fromFile(
        videoFilePath,
        filename: path.basename(videoFilePath),
      );

      // Backend stores uploaded video's public URL in video_link.
      parameters.remove("video_link");
    }

    if (mainImage != null) {
      MultipartFile image = await MultipartFile.fromFile(
        mainImage.path,
        filename: path.basename(mainImage.path),
      );
      parameters[Api.image] = image;
    }

    if (otherImages != null && otherImages.isNotEmpty) {
      List<Future<MultipartFile>> futures = otherImages.map((imageFile) {
        return MultipartFile.fromFile(
          imageFile.path,
          filename: path.basename(imageFile.path),
        );
      }).toList();

      List<MultipartFile> galleryImages = await Future.wait(futures);

      if (galleryImages.isNotEmpty) {
        parameters[Api.galleryImages] = galleryImages;
      }
    }

    if (itemDetails.containsKey('translations')) {
      parameters['translations'] = itemDetails['translations'];
    }
    if (itemDetails.containsKey('custom_field_translations')) {
      parameters['custom_field_translations'] =
          itemDetails['custom_field_translations'];
    }

    Map<String, dynamic> response = await Api.post(
      url: Api.updateItemApi,
      parameter: parameters,
    );

    return ItemModel.fromJson(response['data'][0]);
  }

  Future<void> deleteItem({int? id, Iterable<int>? ids}) async {
    assert(
      (id != null) ^ (ids != null),
      "Either id or ids should be present but not both",
    );
    Map<String, dynamic> parameters = {};
    if (id != null) {
      parameters[Api.itemId] = id;
    } else {
      parameters[Api.itemIds] = ids!.join(",");
    }
    await Api.post(url: Api.deleteItemApi, parameter: parameters);
  }

  Future<void> itemTotalClick(int id) async {
    await Api.post(url: Api.setItemTotalClickApi, parameter: {Api.itemId: id});
  }

  Future<Map> makeAnOfferItem(int id, double? amount) async {
    Map response = await Api.post(
      url: Api.itemOfferApi,
      parameter: {Api.itemId: id, if (amount != null) Api.amount: amount},
    );
    return response;
  }

  Future<DataOutput<ItemModel>> searchItem(
    String query,
    ItemFilter? filter, {
    required int page,
  }) async {
    Map<String, dynamic> parameters = {
      Api.search: query,
      Api.page: page,
      if (filter != null) ...filter.toJson,
    };

    if (filter != null) {
      parameters.remove(Api.area);
      if (filter.customFields != null) {
        parameters.addAll(filter.customFields!);
      }
    }

    Map<String, dynamic> response = await Api.get(
      url: Api.getItemApi,
      queryParameters: parameters,
    );

    List<ItemModel> items = (response['data']['data'] as List)
        .map((e) => ItemModel.fromJson(e))
        .toList();

    return DataOutput(total: response['data']['total'] ?? 0, modelList: items);
  }

  Future<Json> getItem({required ItemMetaData metadata, int page = 1}) async {
    try {
      final response = await Api.get(
        url: Api.getItemApi,
        queryParameters: {...metadata.toJson, Api.page: page},
      );

      final items = JsonHelper.parseList(
        response['data']['data'] as List?,
        ItemModel.fromJson,
      );

      final hasMore = items.length == response['data']['per_page'] as int;

      return {'data': items, 'has_more': hasMore};
    } on Exception catch (e, stack) {
      log(e.toString(), name: 'getItem');
      log('$stack', name: 'getItem');
      throw ApiException(e.toString());
    }
  }
}
