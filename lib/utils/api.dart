import 'dart:io';

import 'package:curl_logger_dio_interceptor/curl_logger_dio_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:eClassify/app/routes.dart';
import 'package:eClassify/app_config.dart';
import 'package:eClassify/data/cubits/chat/blocked_users_list_cubit.dart';
import 'package:eClassify/data/cubits/chat/get_buyer_chat_users_cubit.dart';
import 'package:eClassify/data/cubits/favorite/favorite_cubit.dart';
import 'package:eClassify/data/cubits/item/job_application/fetch_job_application_cubit.dart';
import 'package:eClassify/data/cubits/report/item_report_list_cubit.dart';
import 'package:eClassify/data/cubits/system/user_details.dart';
import 'package:eClassify/utils/app_session.dart';
import 'package:eClassify/utils/constant.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/helper_utils.dart';
import 'package:eClassify/utils/hive_utils.dart';
import 'package:eClassify/utils/log.dart';
import 'package:eClassify/utils/network_request_interseptor.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class ApiException implements Exception {
  ApiException(this.errorMessage);

  dynamic errorMessage;

  @override
  String toString() {
    return errorMessage.toString();
  }
}

class Api {
  static final String _baseUrl = () {
    // Start with the compile-time host URL
    var url = AppConfig.hostUrl.trim();

    // Remove any trailing slashes
    url = url.replaceAll(RegExp(r'/+$'), '');

    // Append the correct '/api/' suffix
    return '$url/api/';
  }();

  static Dio _dio = Dio()
    ..interceptors.addAll([
      NetworkRequestInterceptor(),
      CurlLoggerDioInterceptor(printOnSuccess: true),
    ]);

  static bool _isProcessing = false;

  static bool _isHandshakeError(DioException e) {
    return e.error is HandshakeException;
  }

  static bool _isNetworkError(DioException e) {
    return e.error is SocketException ||
        e.error is HandshakeException ||
        e.type == DioExceptionType.connectionError;
  }

  static String _resolveApiErrorMessage(DioException e) {
    if (_isNetworkError(e)) return "no-internet";

    final responseData = e.response?.data;
    if (responseData is Map) {
      final errors = responseData['errors'];
      if (errors is Map) {
        for (final value in errors.values) {
          if (value is List && value.isNotEmpty) {
            final message = value.first?.toString().trim();
            if (message != null && message.isNotEmpty) return message;
          }
          final message = value?.toString().trim();
          if (message != null && message.isNotEmpty) return message;
        }
      }

      final message = responseData['message']?.toString().trim();
      if (message != null && message.isNotEmpty) return message;
    }

    return "Something went wrong with error ${e.response?.statusCode}";
  }

  static Future<Response<dynamic>> _getWithRetry({
    required String path,
    Map<String, dynamic>? queryParameters,
    bool addContentLanguage = true,
    int maxRetries = 2,
  }) async {
    DioException? lastError;

    for (int attempt = 0; attempt <= maxRetries; attempt++) {
      try {
        print("path: $path");
        return await _dio.get(
          path,
          queryParameters: queryParameters,
          options: Options(
            headers: headers(addContentLanguage: addContentLanguage),
          ),
        );
      } on DioException catch (e) {
        lastError = e;
        final shouldRetry = _isHandshakeError(e) && attempt < maxRetries;
        if (!shouldRetry) {
          rethrow;
        }
        await Future.delayed(Duration(milliseconds: 350 * (attempt + 1)));
      }
    }

    throw lastError!;
  }

  static Map<String, dynamic> headers({
    bool addContentLanguage = true,
    bool addAcceptLanguage = false,
  }) {
    final token = HiveUtils.isUserAuthenticated() ? HiveUtils.getJWT() : null;
    final headersMap = <String, dynamic>{
      if (token != null) "Authorization": "Bearer $token",
      "Accept": "application/json",
      if (addContentLanguage)
        "Content-Language": AppSession.currentLanguageCode,
    };

    return headersMap;
  }

  //Twilio API
  static const String getTwilioOtp = 'get-otp';
  static const String verifyTwilioOtp = 'verify-otp';

  static String loginApi = "user-signup";
  static String logoutApi = "logout";
  static String userExistsApi = "user-exists";
  static String resetPasswordApi = "reset-password";
  static String passwordResetRequestApi = "password-reset/request";
  static String passwordResetVerifyApi = "password-reset/verify";
  static String passwordResetCompleteApi = "password-reset/complete";
  static String updateProfileApi = "update-profile";
  static String userProfile = 'get-user-info';
  static String getSliderApi = "get-slider";
  static String getCategoriesApi = "get-categories";
  static String getCarModelsApi = "get-car-models";
  static String getItemApi = "get-item";
  static String getMyItemApi = "my-items";
  static String getNotificationListApi = "get-notification-list";
  static String deleteUserApi = "delete-user";
  static String manageFavouriteApi = "manage-favourite";
  static String getPackageApi = "get-package";
  static String getServicePackagesApi = "get-service-packages";
  static String myServiceBookingsApi = "my-service-bookings";
  static String getLanguageApi = "get-languages";
  static String getPaymentSettingsApi = "get-payment-settings";
  static String getSystemSettingsApi = "get-system-settings";
  static String getCurrenciesApi = "get-currencies";
  static String getFavoriteItemApi = "get-favourite-item";
  static String updateItemStatusApi = "update-item-status";
  static String getReportReasonsApi = "get-report-reasons";
  static String addReportsApi = "add-reports";
  static String getCustomFieldsApi = "get-customfields";
  static String getFeaturedSectionApi = "get-featured-section";
  static String updateItemApi = "update-item";
  static String addItemApi = "add-item";
  static String deleteItemApi = "delete-item";
  static String setItemTotalClickApi = "set-item-total-click";
  static String makeItemFeaturedApi = "make-item-featured";
  static String assignFreePackageApi = "assign-free-package";
  static String getLimitsOfPackageApi = "get-limits";
  static String getPaymentIntentApi = "payment-intent";
  static String getTipsApi = "tips";
  static String getCountriesApi = "countries";
  static String getStatesApi = "states";
  static String getCitiesApi = "cities";
  static String getAreasApi = "areas";
  static String getBlogApi = "blogs";
  static String latestFuelPricesApi = "fuel-prices/latest";
  static String startupAdsApi = "startup-ads";
  static String newsApi = "news";
  static String getFaqApi = "faq";
  static String getItemBuyerListApi = "item-buyer-list";
  static String getSellerApi = "get-seller";
  static String addItemReviewApi = "add-item-review";
  static String getVerificationFieldApi = "verification-fields";
  static String sendVerificationRequestApi = "send-verification-request";
  static String getVerificationRequestApi = "verification-request";
  static String getMyReviewApi = "my-review";
  static String addReviewReportApi = "add-review-report";
  static String renewItemApi = "renew-item";
  static String bankTransferUpdateApi = "bank-transfer-update";
  static String applyForJobApi = "job-apply";
  static String getJobApplicationsApi = "get-job-applications";
  static String myJobApplicationsApi = "my-job-applications";
  static String updateJobApplicationsStatusApi =
      "update-job-applications-status";
  static String getLocationApi = "get-location";

  static String sendMessageApi = "send-message";
  static String getChatListApi = "chat-list";
  static String itemOfferApi = "item-offer";
  static String chatMessagesApi = "chat-messages";
  static String blockUserApi = "block-user";
  static String unBlockUserApi = "unblock-user";
  static String blockedUsersListApi = "blocked-users";
  static String getPaymentDetailsApi = "payment-transactions";

  static String userPurchasePackageApi = "user-purchase-package";
  static String deleteInquiryApi = "delete-inquiry";
  static String setItemEnquiryApi = "set-item_-inquiry";
  static String getItemApiEnquiry = "get-item-inquiry";
  static String interestedUsersApi = "interested-users";
  static String storeAdvertisementApi = "store-advertisement";
  static String deleteAdvertisementApi = "delete-advertisement";
  static String deleteChatMessageApi = "delete-chat-message";

  //params
  static String id = "id";
  static String itemId = "item_id";
  static String itemIds = 'item_ids';
  static String renewItem = 'renew-item';
  static String mobile = "mobile";
  static String type = "type";
  static String itemOfferId = "item_offer_id";
  static String flag = "flag";
  static String firebaseId = "firebase_id";
  static String profile = "profile";
  static String fcmId = "fcm_id";
  static String address = "address";
  static String clientAddress = "client_address";
  static String email = "email";
  static String name = "name";
  static String amount = "amount";
  static String error = "error";
  static String message = "message";
  static String showOnlyToPremium = "show_only_to_premium";
  static String loginType = "logintype";
  static String isActive = "isActive";
  static String image = "image";
  static String category = "category";
  static String typeids = "typeids";
  static String userid = "userid";
  static String measurement = "measurement";
  static String categoryId = "category_id";
  static String brandName = "brand_name";
  static String title = "title";
  static String description = "description";
  static String price = "price";
  static String galleryImages = "gallery_images";
  static String purchaseToken = "purchase_token";
  static String resume = "resume";
  static String reportReasonId = "report_reason_id";
  static String otherMessage = "other_message";
  static String typeId = "type_id";
  static String itemType = "item_type";
  static String imageUrl = "image_url";
  static String gallery = "gallery";
  static String parameterTypes = "parameter_types";
  static String status = "status";
  static String platform = "platform";
  static String totalView = "total_view";
  static String slug = "slug";
  static String addedBy = "added_by";
  static String state = "state";
  static String city = "city";
  static String languageCode = "language_code";
  static String country = "country";
  static String areaId = "area_id";
  static String area = "area";
  static String radius = "radius";
  static String latitude = "latitude";
  static String longitude = "longitude";
  static String lat = "lat";
  static String lng = "lng";
  static String lang = "lang";
  static String placeId = "place_id";

  static String aboutUs = "about_us";
  static String contactUs = "contact_us";
  static String termsAndConditions = "terms_conditions";
  static String privacyPolicy = "privacy_policy";
  static String refundPolicy = "refund_policy";
  static String currencySymbol = "currency_symbol";
  static String company = "company";
  static String data = "data";
  static String customerId = "customer_id";
  static String customersId = "customers_id";
  static String search = "search";
  static String createdAt = "created_at";
  static String sendType = "send_type";
  static String created = "created";
  static String compName = "company_name";
  static String compWebsite = "company_website";
  static String compEmail = "company_email";
  static String compAdrs = "company_address";
  static String tele1 = "company_tel1";
  static String tele2 = "company_tel2";
  static String maintenanceMode = "maintenance_mode";
  static String maxPrice = "max_price";
  static String minPrice = "min_price";
  static String postedSince = "posted_since";
  static String file = "file";
  static String audio = "audio";
  static String blockedUserId = "blocked_user_id";
  static String userId = "user_id";

  static String item = "item";
  static String page = "page";
  static String topRated = "top_rated";
  static String promoted = "promoted";
  static String packageId = "package_id";
  static String paymentMethod = "payment_method";
  static String notification = "notification";
  static String v360degImage = "threeD_image";
  static String videoLink = "video_link";
  static String categoryIds = "category_ids";
  static String sortBy = "sort_by";
  static String sortOrder = "sort_order";
  static String stateId = "state_id";
  static String countryId = "country_id";
  static String cityId = "city_id";
  static String countryCode = "country_code";
  static String regionCode = 'region_code';
  static String personalDetail = "show_personal_details";
  static String soldTo = "sold_to";
  static String ratings = "ratings";
  static String review = "review";
  static String platformType = "platform_type";
  static String sellerReviewId = "seller_review_id";
  static String reportReason = "report_reason";
  static String featuredSectionId = "featured_section_id";
  static String packageType = "package_type";
  static String paymentTransectionId = "payment_transection_id";
  static String paymentReceipt = "payment_receipt";
  static String jobId = "job_id";
  static String popularItems = "popular_items";
  static String advertisement = "advertisement";
  static String bankTransfer = "bankTransfer";
  static String currencyId = "currency_id";
  static String accountHolderName = "account_holder_name";
  static String accountNumber = "account_number";
  static String bankName = "bank_name";
  static String ifscSwiftCode = "ifsc_swift_code";

  static Future<Map<String, dynamic>> post({
    required String url,
    dynamic parameter,
    Options? options,
  }) async {
    try {
      late FormData formData;

      if (parameter is Map<String, dynamic>) {
        Map<String, dynamic> formMap = {};

        parameter.forEach((key, value) {
          if (value is File) {
            formMap[key] = MultipartFile.fromFileSync(
              value.path,
              filename: value.path.split('/').last,
            );
          } else if (value is List<File>) {
            formMap[key] = value
                .map(
                  (file) => MultipartFile.fromFileSync(
                    file.path,
                    filename: file.path.split('/').last,
                  ),
                )
                .toList();
          } else {
            formMap[key] = value;
          }
        });

        formData = FormData.fromMap(formMap, ListFormat.multiCompatible);
      } else {
        throw ArgumentError(
          'Invalid parameter type. Expected Map<String, dynamic>.',
        );
      }

      final response = await _dio.post(
        '$_baseUrl$url',
        data: formData,
        options: Options(
          contentType: "multipart/form-data",
          headers: headers(),
        ),
      );

      var resp = response.data;

      if (resp['error'] ?? false) {
        throw ApiException(resp['message'].toString());
      }

      return Map.from(resp);
    } on DioException catch (e, st) {
      Log.error(e.toString(), e, st);
      if (e.response?.statusCode == 401) {
        userExpired();
      }

      if (e.response?.statusCode == 503) {
        throw "server-not-available";
      }

      throw ApiException(_resolveApiErrorMessage(e));
    } on ApiException catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.errorMessage);
    } catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.toString());
    }
  }

  static void userExpired() {
    if (!_isProcessing) {
      _isProcessing = true;
      HelperUtils.showSnackBarMessage(
        Constant.navigatorKey.currentContext!,
        "userIsDeactivated".translate(Constant.navigatorKey.currentContext!),
        messageDuration: 3,
        isFloating: true,
      );
      Future.delayed(Duration(seconds: 2), () async {
        Constant.navigatorKey.currentContext!.read<UserDetailsCubit>().clear();
        Constant.navigatorKey.currentContext!
            .read<FavoriteCubit>()
            .resetState();
        Constant.navigatorKey.currentContext!
            .read<ItemReportListCubit>()
            .clear();
        Constant.navigatorKey.currentContext!
            .read<GetBuyerChatListCubit>()
            .resetState();
        Constant.navigatorKey.currentContext!
            .read<FetchJobApplicationCubit>()
            .resetState();
        Constant.navigatorKey.currentContext!
            .read<BlockedUsersListCubit>()
            .resetState();
        await HiveUtils.clear();
        await HiveUtils.logoutUser(
          Constant.navigatorKey.currentContext!,
          onLogout: () {
            HelperUtils.killPreviousPages(
              Constant.navigatorKey.currentContext!,
              Routes.login,
              null,
            );
          },
        );
        _isProcessing = false;
      });
    }
  }

  static Future<Map<String, dynamic>> delete({
    required String url,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.delete(
        '$_baseUrl$url',
        queryParameters: queryParameters,
        options: Options(headers: headers()),
      );

      if (response.data['error'] == true) {
        throw ApiException(response.data['message'].toString());
      }
      return Map.from(response.data);
    } on DioException catch (e, st) {
      Log.error(e.toString(), e, st);
      if (e.response?.statusCode == 401) {
        userExpired();
      }
      if (e.response?.statusCode == 503) {
        throw "server-not-available";
      }

      throw ApiException(_resolveApiErrorMessage(e));
    } on ApiException catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.errorMessage);
    } catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.toString());
    }
  }

  static Future<Map<String, dynamic>> get({
    required String url,
    Map<String, dynamic>? queryParameters,
    bool addContentLanguage = true,
  }) async {
    try {
      final response = await _getWithRetry(
        path: '$_baseUrl$url',
        queryParameters: queryParameters,
        addContentLanguage: addContentLanguage,
      );

      if (response.data['error'] == true) {
        throw ApiException(response.data['message'].toString());
      }
      return Map.from(response.data);
    } on DioException catch (e, st) {
      Log.error(e.toString(), e, st);
      if (e.response?.statusCode == 401) {
        userExpired();
      }
      if (e.response?.statusCode == 503) {
        throw "server-not-available";
      }
      throw ApiException(_resolveApiErrorMessage(e));
    } on ApiException catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.errorMessage);
    } catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.toString());
    }
  }

  static Future<void> download({
    required String url,
    required String savePath,
    CancelToken? cancelToken,
    ValueChanged<double>? onUpdate,
  }) async {
    try {
      await _dio.download(
        url,
        savePath,
        cancelToken: cancelToken,
        options: Options(headers: {HttpHeaders.acceptEncodingHeader: '*'}),
        onReceiveProgress: onUpdate != null
            ? (count, total) {
                final percentage = (count / total) * 100;
                onUpdate(percentage < 0.0 ? 99.0 : percentage);
              }
            : null,
      );
    } on DioException catch (e, st) {
      Log.error(e.toString(), e, st);
      if (e.response?.statusCode == 401) {
        userExpired();
      }
      if (e.response?.statusCode == 503) {
        throw "server-not-available";
      }

      throw ApiException(_resolveApiErrorMessage(e));
    } on ApiException catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.errorMessage);
    } on Exception catch (e, st) {
      Log.error(e.toString(), e, st);
      throw ApiException(e.toString());
    }
  }
}
