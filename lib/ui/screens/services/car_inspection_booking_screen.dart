import 'package:eClassify/data/cubits/service/service_booking_form_cubit.dart';
import 'package:eClassify/utils/api.dart';
import 'package:eClassify/data/model/car_model_model.dart';
import 'package:eClassify/data/model/location/location_node.dart' show City;
import 'package:eClassify/data/model/service/service_package_model.dart';
import 'package:eClassify/ui/theme/service_theme_utils.dart';
import 'package:eClassify/ui/theme/theme.dart';
import 'package:eClassify/ui/screens/services/widgets/service_form_fields.dart';
import 'package:eClassify/ui/screens/services/widgets/service_car_picker_sheet.dart';
import 'package:eClassify/ui/screens/services/widgets/service_city_picker.dart';
import 'package:eClassify/ui/screens/services/service_booking_navigator.dart';
import 'package:eClassify/utils/custom_text.dart';
import 'package:eClassify/utils/extensions/extensions.dart';
import 'package:eClassify/utils/extensions/lib/gap.dart';
import 'package:eClassify/utils/ui_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:eClassify/data/cubits/system/get_api_keys_cubit.dart';
import 'package:eClassify/app/routes.dart';
import 'package:eClassify/data/model/service/service_request_model.dart';

class CarInspectionBookingScreen extends StatefulWidget {
  const CarInspectionBookingScreen({
    required this.package,
    required this.showSelectedPackage,
    super.key,
  });

  final ServicePackageModel package;
  final bool showSelectedPackage;

  static Route route(RouteSettings settings) {
    final arguments = settings.arguments! as Map<String, dynamic>;
    return MaterialPageRoute(
      settings: settings,
      builder: (_) => BlocProvider(
        create: (_) => ServiceBookingFormCubit(
          package: arguments['package'] as ServicePackageModel,
          flowType: ServiceBookingFlowType.inspection,
          showSelectedPackage:
              arguments['showSelectedPackage'] as bool? ?? true,
        )..initialize(),
        child: CarInspectionBookingScreen(
          package: arguments['package'] as ServicePackageModel,
          showSelectedPackage:
              arguments['showSelectedPackage'] as bool? ?? true,
        ),
      ),
    );
  }

  @override
  State<CarInspectionBookingScreen> createState() =>
      _CarInspectionBookingScreenState();
}

class _CarInspectionBookingScreenState
    extends State<CarInspectionBookingScreen> {
  final TextEditingController _fullNameController = TextEditingController();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _carVariantController = TextEditingController();
  final TextEditingController _visitAreaController = TextEditingController();

  String? _localPaymentMethod;
  final TextEditingController _paymentMobileController =
      TextEditingController();
  double? _inspectionQuotePrice;
  bool _isQuoteLoading = false;
  String _inspectionLocationType = 'customer_location';

  final List<_InspectionStep> _steps = const [
    _InspectionStep(title: 'Basic info', headline: "Let's get you started"),
    _InspectionStep(title: 'Expert visit', headline: 'Book expert visit'),

    _InspectionStep(title: 'Checkout', headline: 'Complete your booking'),
  ];

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _captureInspectionLead();
    });
    final cubit = context.read<ServiceBookingFormCubit>();
    _fullNameController.text = cubit.state.fullName;
    _phoneController.text = cubit.state.phoneNumber;
    _carVariantController.text = cubit.state.carVariant;
    _visitAreaController.text = cubit.state.visitArea;

    _fullNameController.addListener(() {
      cubit.updateFullName(_fullNameController.text);
    });
    _phoneController.addListener(() {
      cubit.updatePhoneNumber(_phoneController.text);
    });
    _carVariantController.addListener(() {
      cubit.updateCarVariant(_carVariantController.text);
    });
    _visitAreaController.addListener(() {
      cubit.updateVisitArea(_visitAreaController.text);
    });
  }

  @override
  void dispose() {
    _fullNameController.dispose();
    _phoneController.dispose();
    _carVariantController.dispose();
    _visitAreaController.dispose();
    _paymentMobileController.dispose();
    super.dispose();
  }

  Future<void> _selectCity() async {
    final cubit = context.read<ServiceBookingFormCubit>();
    final state = cubit.state;

    if (state.cities.isEmpty && state.isLoadingCities) return;

    if (state.cities.isEmpty && state.citiesErrorMessage != null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(state.citiesErrorMessage!)));
      return;
    }

    final result = await ServiceCityPicker.show(
      context: context,
      selectedCity: state.selectedLivingCity,
      cities: state.cities,
    );

    if (result == null) return;
    cubit.selectLivingCity(result);
  }

  Future<void> _selectVisitCity() async {
    final cubit = context.read<ServiceBookingFormCubit>();
    final state = cubit.state;

    if (state.cities.isEmpty && state.isLoadingCities) return;

    if (state.cities.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No cities are available right now.')),
      );
      return;
    }

    final result = await ServiceCityPicker.show(
      context: context,
      selectedCity: state.selectedLivingCity,
      cities: state.cities,
    );

    if (result == null) return;

    final cityName = result.name.toString();

    _visitAreaController.text = cityName;
    cubit.updateVisitArea(cityName);

    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _loadInspectionQuote() async {
    final state = context.read<ServiceBookingFormCubit>().state;

    if (state.selectedCar == null) return;

    setState(() {
      _isQuoteLoading = true;
    });

    try {
      final packageQuery = widget.package.id > 0
          ? '&service_package_id=${widget.package.id}'
          : '';

      final response = await Api.get(
        url:
            'car-inspection-price-quote?car_model_id=${state.selectedCar!.id}$packageQuery',
      );

      final rawData = response['data'];
      final data = rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{};

      final parsed = double.tryParse(data['price']?.toString() ?? '');

      if (mounted) {
        setState(() {
          _inspectionQuotePrice = parsed;
          _isQuoteLoading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _inspectionQuotePrice = null;
          _isQuoteLoading = false;
        });
      }
    }
  }

  Future<void> _continueToCheckout() async {
    await _loadInspectionQuote();

    if (!mounted) return;

    context.read<ServiceBookingFormCubit>().continueToCheckoutStep();
  }

  void _choosePaymentMethod(String method) {
    setState(() {
      _localPaymentMethod = method;
      _paymentMobileController.clear();
    });

    context.read<ServiceBookingFormCubit>().selectPaymentMethod(method);
  }

  Future<void> _submitInspectionPayment() async {
    final cubit = context.read<ServiceBookingFormCubit>();
    final method = _localPaymentMethod;

    if (method == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a payment method.')),
      );
      return;
    }

    if (method != 'bankTransfer') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select Manual Bank Transfer.')),
      );
      return;
    }

    final apiKeysCubit = context.read<GetApiKeysCubit>();

    if (apiKeysCubit.state is! GetApiKeysSuccess) {
      await apiKeysCubit.fetch();
    }

    if (!mounted) return;

    final state = apiKeysCubit.state;

    if (state is! GetApiKeysSuccess) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to load bank details.')),
      );
      return;
    }

    if (state.bankTransferStatus != 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bank Transfer is currently unavailable.'),
        ),
      );
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        Widget detail(String label, String? value) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                SelectableText(
                  (value == null || value.trim().isEmpty) ? '—' : value,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        }

        return AlertDialog(
          title: const Text('Bank Account Details'),
          content: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Transfer the inspection amount to the account below. After confirmation, upload your payment receipt for verification.',
                ),
                const SizedBox(height: 18),
                detail('Account Holder', state.bankAccountHolder),
                detail('Account Number', state.bankAccountNumber),
                detail('Bank Name', state.bankName),
                detail('SWIFT / IFSC Code', state.bankIfscSwiftCode),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Confirm Payment'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    cubit.submit();
  }

  Future<void> _selectCar() async {
    final cubit = context.read<ServiceBookingFormCubit>();
    final state = cubit.state;
    final car = await ServiceCarPickerSheet.show(
      context: context,
      cars: state.carModels,
      selectedCar: state.selectedCar,
    );

    if (car == null) return;
    cubit.selectCar(car);
  }

  Future<void> _captureInspectionLead() async {
    try {
      await Api.post(
        url: 'car-service-lead/opened',
        parameter: {
          'service_type': 'car_inspection',
          'session_key': DateTime.now().millisecondsSinceEpoch.toString(),
        },
      );
    } catch (_) {
      // Lead capture must never block booking.
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ServiceBookingFormCubit, ServiceBookingFormState>(
      listenWhen: (previous, current) =>
          previous.feedbackToken != current.feedbackToken ||
          previous.submissionToken != current.submissionToken ||
          previous.fullName != current.fullName ||
          previous.phoneNumber != current.phoneNumber ||
          previous.carVariant != current.carVariant ||
          previous.visitArea != current.visitArea,
      listener: (context, state) {
        _syncController(_fullNameController, state.fullName);
        _syncController(_phoneController, state.phoneNumber);
        _syncController(_carVariantController, state.carVariant);
        _syncController(_visitAreaController, state.visitArea);

        if (state.submissionResult != null && state.submissionToken > 0) {
          if (state.submissionResult!.type ==
              ServiceRequestType.carInspection) {
            Navigator.of(context).pushNamedAndRemoveUntil(
              Routes.transactionHistory,
              (route) => route.isFirst,
            );
          } else {
            ServiceBookingNavigator.showSuccess(
              context,
              state.submissionResult!,
            );
          }
          return;
        }

        if (state.feedbackMessage == null) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(state.feedbackMessage!)));
        context.read<ServiceBookingFormCubit>().clearFeedback();
      },
      builder: (context, state) {
        return Scaffold(
          backgroundColor: context.color.primaryColor,
          body: SafeArea(
            child: Column(
              children: [
                _InspectionBookingHeader(
                  title: _steps[state.currentStepIndex].title,
                  headline: _steps[state.currentStepIndex].headline,
                  steps: _steps,
                  currentStepIndex: state.currentStepIndex,
                  onBack: () {
                    if (state.currentStepIndex == 0) {
                      Navigator.of(context).pop();
                    } else {
                      context.read<ServiceBookingFormCubit>().goBackStep();
                    }
                  },
                ),
                Expanded(
                  child: Container(
                    width: double.infinity,
                    color: context.color.secondaryColor,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 22, 18, 28),
                      child: state.currentStepIndex == 0
                          ? _InspectionBasicInfoStep(
                              package: widget.package,
                              showSelectedPackage: widget.showSelectedPackage,
                              fullNameController: _fullNameController,
                              phoneController: _phoneController,
                              carVariantController: _carVariantController,
                              selectedLivingCity: state.selectedLivingCity,
                              selectedCar: state.selectedCar,
                              selectedModelYear: state.selectedModelYear,
                              isUsedCar: state.isUsedCar,
                              isLoadingCars: state.isLoadingCars,
                              onSelectLivingCity: _selectCity,
                              onSelectCar: _selectCar,
                              onSelectModelYear: (year) {
                                context
                                    .read<ServiceBookingFormCubit>()
                                    .selectModelYear(year);
                              },
                              onCarTypeChanged: (isUsed) {
                                context
                                    .read<ServiceBookingFormCubit>()
                                    .updateCarType(isUsed);
                              },
                            )
                          : state.currentStepIndex == 1
                          ? _InspectionVisitStep(
                              package: widget.package,
                              showSelectedPackage: widget.showSelectedPackage,
                              visitAreaController: _visitAreaController,
                              inspectionLocationType: _inspectionLocationType,
                              selectedVisitDate: state.selectedVisitDate,
                              selectedTimeSlot: state.selectedTimeSlot,
                              availableDates: state.availableDates,
                              timeSlots: state.timeSlots,
                              onLocationTypeChanged: (value) {
                                setState(() {
                                  _inspectionLocationType = value;
                                  _visitAreaController.clear();
                                });

                                context
                                    .read<ServiceBookingFormCubit>()
                                    .selectInspectionLocationType(value);

                                context
                                    .read<ServiceBookingFormCubit>()
                                    .updateVisitArea('');
                              },
                              onSelectVisitCity: _selectVisitCity,
                              onDateSelected: (date) {
                                context
                                    .read<ServiceBookingFormCubit>()
                                    .selectVisitDate(date);
                              },
                              onTimeSlotSelected: (slot) {
                                context
                                    .read<ServiceBookingFormCubit>()
                                    .selectTimeSlot(slot);
                              },
                            )
                          : _InspectionCheckoutStep(
                              package: widget.package,
                              displayPrice: _inspectionQuotePrice,
                              isQuoteLoading: _isQuoteLoading,
                              selectedPaymentMethod: _localPaymentMethod,
                              paymentMobileController: _paymentMobileController,
                              isSubmitting: state.isSubmitting,
                              onPaymentSelected: _choosePaymentMethod,
                              onPaymentMobileChanged: (value) {
                                context
                                    .read<ServiceBookingFormCubit>()
                                    .updatePaymentMobile(value);
                              },
                              onPay: _submitInspectionPayment,
                            ),
                    ),
                  ),
                ),
                Container(
                  color: context.color.secondaryColor,
                  padding: EdgeInsets.fromLTRB(
                    18,
                    8,
                    18,
                    MediaQuery.of(context).padding.bottom + 14,
                  ),
                  child: UiUtils.buildButton(
                    context,
                    onPressed: state.currentStepIndex == 0
                        ? context
                              .read<ServiceBookingFormCubit>()
                              .continueToVisitStep
                        : state.currentStepIndex == 1
                        ? _continueToCheckout
                        : _submitInspectionPayment,
                    buttonTitle: state.currentStepIndex == 0
                        ? 'Continue'
                        : state.currentStepIndex == 1
                        ? 'Continue to Checkout'
                        : 'Proceed to Payment',
                    isInProgress: state.isSubmitting,
                    disabled: state.isSubmitting,
                    radius: 28,
                    height: 58,
                    buttonColor: context.color.territoryColor,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _syncController(TextEditingController controller, String value) {
    if (controller.text == value) return;
    controller.value = controller.value.copyWith(
      text: value,
      selection: TextSelection.collapsed(offset: value.length),
      composing: TextRange.empty,
    );
  }
}

class _InspectionBookingHeader extends StatelessWidget {
  const _InspectionBookingHeader({
    required this.title,
    required this.headline,
    required this.steps,
    required this.currentStepIndex,
    required this.onBack,
  });

  final String title;
  final String headline;
  final List<_InspectionStep> steps;
  final int currentStepIndex;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
      decoration: BoxDecoration(
        color: context.color.secondaryColor,
        border: Border(bottom: BorderSide(color: context.color.borderColor)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                onTap: onBack,
                borderRadius: BorderRadius.circular(16),
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: serviceMutedSurface(context),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.color.borderColor),
                  ),
                  child: Icon(
                    Icons.arrow_back_ios_new,
                    color: context.color.textDefaultColor,
                    size: 20,
                  ),
                ),
              ),
              12.hGap,
              Expanded(
                child: CustomText(
                  title,
                  fontSize: context.font.extraLarge,
                  fontWeight: FontWeight.w700,
                  color: context.color.textDefaultColor,
                ),
              ),
            ],
          ),
          8.vGap,
          CustomText(
            'Inspection service',
            fontSize: context.font.small,
            fontWeight: FontWeight.w700,
            color: context.color.territoryColor,
          ),
          6.vGap,
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: context.color.primaryColor,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.color.borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  headline,
                  fontSize: context.font.extraLarge,
                  fontWeight: FontWeight.w800,
                  color: context.color.textDefaultColor,
                ),
                4.vGap,
                CustomText(
                  currentStepIndex == 0
                      ? 'Share your basic details to start the inspection request.'
                      : currentStepIndex == 1
                      ? 'Choose the visit location, date, and preferred time slot.'
                      : 'Review service charges and choose a secure payment method.',
                  fontSize: context.font.normal,
                  color: context.color.textLightColor,
                  height: 1.25,
                ),
                10.vGap,
                _InspectionProgressStepper(
                  steps: steps,
                  currentStepIndex: currentStepIndex,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectionProgressStepper extends StatelessWidget {
  const _InspectionProgressStepper({
    required this.steps,
    required this.currentStepIndex,
  });

  final List<_InspectionStep> steps;
  final int currentStepIndex;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: List.generate(steps.length * 2 - 1, (index) {
        if (index.isEven) {
          final stepIndex = index ~/ 2;
          return Expanded(
            child: _StepCircle(
              title: steps[stepIndex].title,
              index: stepIndex,
              isCompleted: stepIndex < currentStepIndex,
              isCurrent: stepIndex == currentStepIndex,
            ),
          );
        }

        final connectorIndex = index ~/ 2;
        final isCompleted = connectorIndex < currentStepIndex;

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Container(
              height: 2,
              color: isCompleted
                  ? serviceSelectionColor(context).withValues(alpha: 0.55)
                  : context.color.borderColor,
            ),
          ),
        );
      }),
    );
  }
}

class _StepCircle extends StatelessWidget {
  const _StepCircle({
    required this.title,
    required this.index,
    required this.isCompleted,
    required this.isCurrent,
  });

  final String title;
  final int index;
  final bool isCompleted;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final accentColor = serviceSelectionColor(context);
    final isActive = isCompleted || isCurrent;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: isActive ? accentColor : context.color.secondaryColor,
            shape: BoxShape.circle,
            border: Border.all(
              color: isActive ? accentColor : context.color.borderColor,
              width: 1.5,
            ),
          ),
          child: Center(
            child: isCompleted
                ? Icon(
                    Icons.check,
                    color: serviceSelectionForeground(context),
                    size: 18,
                  )
                : CustomText(
                    '${index + 1}',
                    color: isCurrent
                        ? serviceSelectionForeground(context)
                        : context.color.textLightColor,
                    fontWeight: FontWeight.w700,
                  ),
          ),
        ),
        8.vGap,
        CustomText(
          title,
          textAlign: TextAlign.center,
          maxLines: 2,
          fontSize: context.font.small,
          fontWeight: isCurrent ? FontWeight.w700 : FontWeight.w500,
          color: isCurrent
              ? context.color.textDefaultColor
              : context.color.textLightColor,
        ),
      ],
    );
  }
}

class _InspectionBasicInfoStep extends StatelessWidget {
  const _InspectionBasicInfoStep({
    required this.package,
    required this.showSelectedPackage,
    required this.fullNameController,
    required this.phoneController,
    required this.carVariantController,
    required this.selectedLivingCity,
    required this.selectedCar,
    required this.selectedModelYear,
    required this.isUsedCar,
    required this.isLoadingCars,
    required this.onSelectLivingCity,
    required this.onSelectCar,
    required this.onSelectModelYear,
    required this.onCarTypeChanged,
  });

  final ServicePackageModel package;
  final bool showSelectedPackage;
  final TextEditingController fullNameController;
  final TextEditingController phoneController;
  final TextEditingController carVariantController;
  final City? selectedLivingCity;
  final CarModelModel? selectedCar;
  final int? selectedModelYear;
  final bool isUsedCar;
  final bool isLoadingCars;
  final VoidCallback onSelectLivingCity;
  final VoidCallback onSelectCar;
  final ValueChanged<int> onSelectModelYear;
  final ValueChanged<bool> onCarTypeChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showSelectedPackage) ...[
          _SelectedPackageBanner(package: package),
          24.vGap,
        ],
        ServiceTextField(
          title: 'Full name',
          controller: fullNameController,
          textInputAction: TextInputAction.next,
        ),
        18.vGap,
        PakistanPhoneField(
          controller: phoneController,
          textInputAction: TextInputAction.next,
        ),
        18.vGap,
        ServiceSelectionField(
          title: 'Where do you live?',
          value: selectedLivingCity?.name.localized,
          hintText: 'Select city',
          onTap: onSelectLivingCity,
        ),
        18.vGap,
        ServiceSelectionField(
          title: 'Tell us about your car',
          value: selectedCar == null
              ? null
              : '${selectedCar!.brandName} ${selectedCar!.name}',
          hintText: isLoadingCars ? 'Loading cars...' : 'Select car',
          onTap: isLoadingCars ? null : onSelectCar,
          isLoading: isLoadingCars,
        ),
        if (selectedCar != null) ...[
          18.vGap,
          ServiceSelectionField(
            title: 'Model',
            value: selectedModelYear?.toString(),
            hintText: 'Select model year',
            onTap: () async {
              final year = await _showYearPickerSheet(
                context,
                selectedModelYear,
              );
              if (year != null) onSelectModelYear(year);
            },
          ),
          18.vGap,
          ServiceTextField(
            title: 'Car variant',
            controller: carVariantController,
            textInputAction: TextInputAction.done,
          ),
        ],
        18.vGap,
        CustomText(
          'Choose Car Type',
          fontSize: context.font.larger,
          fontWeight: FontWeight.w600,
        ),
        12.vGap,
        Row(
          children: [
            Expanded(
              child: _CarTypeChip(
                label: 'Used Car',
                isSelected: isUsedCar,
                onTap: () => onCarTypeChanged(true),
              ),
            ),
            12.hGap,
            Expanded(
              child: _CarTypeChip(
                label: 'New Car',
                isSelected: !isUsedCar,
                onTap: () => onCarTypeChanged(false),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InspectionVisitStep extends StatelessWidget {
  const _InspectionVisitStep({
    required this.package,
    required this.showSelectedPackage,
    required this.visitAreaController,
    required this.inspectionLocationType,
    required this.selectedVisitDate,
    required this.selectedTimeSlot,
    required this.availableDates,
    required this.timeSlots,
    required this.onLocationTypeChanged,
    required this.onSelectVisitCity,
    required this.onDateSelected,
    required this.onTimeSlotSelected,
  });

  final ServicePackageModel package;
  final bool showSelectedPackage;
  final TextEditingController visitAreaController;
  final String inspectionLocationType;
  final DateTime? selectedVisitDate;
  final _InspectionTimeSlot? selectedTimeSlot;
  final List<DateTime> availableDates;
  final List<_InspectionTimeSlot> timeSlots;
  final ValueChanged<String> onLocationTypeChanged;
  final VoidCallback onSelectVisitCity;
  final ValueChanged<DateTime> onDateSelected;
  final ValueChanged<_InspectionTimeSlot> onTimeSlotSelected;

  @override
  Widget build(BuildContext context) {
    final hasLocation = visitAreaController.text.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showSelectedPackage) ...[
          _SelectedPackageBanner(package: package),
          22.vGap,
        ],

        CustomText(
          'Inspection location',
          fontSize: context.font.larger,
          fontWeight: FontWeight.w700,
        ),

        12.vGap,

        Row(
          children: [
            Expanded(
              child: _InspectionLocationChoice(
                label: 'Your Location',
                icon: Icons.home_outlined,
                selected: inspectionLocationType == 'customer_location',
                onTap: () => onLocationTypeChanged('customer_location'),
              ),
            ),
            10.hGap,
            Expanded(
              child: _InspectionLocationChoice(
                label: 'Inspection Center',
                icon: Icons.location_city_outlined,
                selected: inspectionLocationType == 'inspection_center',
                onTap: () => onLocationTypeChanged('inspection_center'),
              ),
            ),
          ],
        ),

        18.vGap,

        CustomText(
          'Location of visit',
          fontSize: context.font.larger,
          fontWeight: FontWeight.w600,
        ),

        10.vGap,

        InkWell(
          onTap: onSelectVisitCity,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: BoxDecoration(
              color: context.color.secondaryColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: context.color.borderColor),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  color: context.color.textLightColor,
                ),
                12.hGap,
                Expanded(
                  child: CustomText(
                    hasLocation
                        ? visitAreaController.text
                        : inspectionLocationType == 'inspection_center'
                        ? 'Select inspection center city'
                        : 'Select visit city',
                    color: hasLocation
                        ? context.color.textDefaultColor
                        : context.color.textLightColor,
                    fontWeight: hasLocation ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.color.textLightColor,
                ),
              ],
            ),
          ),
        ),

        if (hasLocation) ...[
          24.vGap,

          CustomText(
            'Select a date',
            fontSize: context.font.larger,
            fontWeight: FontWeight.w600,
          ),

          12.vGap,

          SizedBox(
            height: 116,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: availableDates.length,
              separatorBuilder: (_, _) => 10.hGap,
              itemBuilder: (context, index) {
                final date = availableDates[index];

                return _DateSlotCard(
                  date: date,
                  isSelected: _isSameDay(selectedVisitDate, date),
                  onTap: () => onDateSelected(date),
                );
              },
            ),
          ),

          24.vGap,

          CustomText(
            'Select a time slot',
            fontSize: context.font.larger,
            fontWeight: FontWeight.w600,
          ),

          12.vGap,

          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: timeSlots.map((slot) {
              return _TimeSlotChip(
                slot: slot,
                isSelected: selectedTimeSlot?.startHour == slot.startHour,
                onTap: () => onTimeSlotSelected(slot),
              );
            }).toList(),
          ),
        ],
      ],
    );
  }
}

class _InspectionLocationChoice extends StatelessWidget {
  const _InspectionLocationChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 10),
        decoration: BoxDecoration(
          color: selected
              ? serviceAccentSurface(context)
              : context.color.secondaryColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? context.color.territoryColor
                : context.color.borderColor,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              color: selected
                  ? context.color.territoryColor
                  : context.color.textLightColor,
            ),
            7.vGap,
            CustomText(
              label,
              textAlign: TextAlign.center,
              fontWeight: FontWeight.w600,
              color: selected
                  ? context.color.territoryColor
                  : context.color.textDefaultColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _SelectedPackageBanner extends StatelessWidget {
  const _SelectedPackageBanner({required this.package});

  final ServicePackageModel package;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: serviceMutedSurface(context),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.color.borderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: serviceAccentSurface(context),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.verified_outlined,
              color: context.color.territoryColor,
            ),
          ),
          12.hGap,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CustomText(
                  'Selected package',
                  fontSize: context.font.small,
                  color: context.color.textLightColor,
                ),
                4.vGap,
                CustomText(
                  package.name,
                  fontSize: context.font.large,
                  fontWeight: FontWeight.w700,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CarTypeChip extends StatelessWidget {
  const _CarTypeChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? serviceAccentSurface(context)
              : context.color.secondaryColor,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? context.color.territoryColor
                : context.color.borderColor,
          ),
        ),
        child: Center(
          child: CustomText(
            label,
            fontSize: context.font.large,
            fontWeight: FontWeight.w600,
            color: isSelected
                ? context.color.territoryColor
                : context.color.textDefaultColor,
          ),
        ),
      ),
    );
  }
}

class _DateSlotCard extends StatelessWidget {
  const _DateSlotCard({
    required this.date,
    required this.isSelected,
    required this.onTap,
  });

  final DateTime date;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 86,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? serviceSelectionColor(context)
              : serviceMutedSurface(context),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected
                ? serviceSelectionColor(context)
                : context.color.borderColor,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            CustomText(
              _weekdayLabel(date),
              fontSize: context.font.small,
              fontWeight: FontWeight.w700,
              color: isSelected
                  ? serviceSelectionForeground(context)
                  : context.color.textLightColor,
            ),
            8.vGap,
            CustomText(
              '${date.day}',
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: isSelected
                  ? serviceSelectionForeground(context)
                  : context.color.textDefaultColor,
            ),
            4.vGap,
            CustomText(
              _monthLabel(date),
              fontSize: context.font.small,
              fontWeight: FontWeight.w600,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              color: isSelected
                  ? serviceSelectionForeground(context)
                  : context.color.textLightColor,
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeSlotChip extends StatelessWidget {
  const _TimeSlotChip({
    required this.slot,
    required this.isSelected,
    required this.onTap,
  });

  final _InspectionTimeSlot slot;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? serviceSelectionColor(context)
              : serviceMutedSurface(context),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: isSelected
                ? serviceSelectionColor(context)
                : context.color.borderColor,
          ),
        ),
        child: CustomText(
          slot.label,
          fontSize: context.font.normal,
          fontWeight: FontWeight.w600,
          color: isSelected
              ? serviceSelectionForeground(context)
              : context.color.textDefaultColor,
        ),
      ),
    );
  }
}

Future<int?> _showYearPickerSheet(BuildContext context, int? selectedYear) {
  return showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _YearPickerSheet(selectedYear: selectedYear),
  );
}

class _YearPickerSheet extends StatelessWidget {
  const _YearPickerSheet({required this.selectedYear});

  final int? selectedYear;

  @override
  Widget build(BuildContext context) {
    final years = ServiceBookingFormCubit.modelYears;
    return Container(
      height: MediaQuery.of(context).size.height * 0.72,
      decoration: BoxDecoration(
        color: context.color.secondaryColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          12.vGap,
          Container(
            width: 54,
            height: 5,
            decoration: BoxDecoration(
              color: context.color.borderColor,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          18.vGap,
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Expanded(
                  child: CustomText(
                    'Select model year',
                    fontSize: context.font.extraLarge,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          12.vGap,
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 18),
              itemCount: years.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final year = years[index];
                final isSelected = selectedYear == year;

                return InkWell(
                  onTap: () => Navigator.of(context).pop(year),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? serviceAccentSurface(context)
                          : serviceMutedSurface(context),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: isSelected
                            ? context.color.territoryColor
                            : context.color.borderColor,
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: CustomText(
                            '$year',
                            fontSize: context.font.large,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (isSelected)
                          Icon(
                            Icons.check_circle,
                            color: context.color.territoryColor,
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectionStep {
  final String title;
  final String headline;

  const _InspectionStep({required this.title, required this.headline});
}

typedef _InspectionTimeSlot = ServiceBookingTimeSlot;

String _weekdayLabel(DateTime date) {
  const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return labels[date.weekday - 1];
}

String _monthLabel(DateTime date) {
  const labels = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return labels[date.month - 1];
}

bool _isSameDay(DateTime? left, DateTime right) {
  if (left == null) return false;
  return left.year == right.year &&
      left.month == right.month &&
      left.day == right.day;
}

class _InspectionCheckoutStep extends StatelessWidget {
  const _InspectionCheckoutStep({
    required this.package,
    required this.displayPrice,
    required this.isQuoteLoading,
    required this.selectedPaymentMethod,
    required this.paymentMobileController,
    required this.isSubmitting,
    required this.onPaymentSelected,
    required this.onPaymentMobileChanged,
    required this.onPay,
  });

  final ServicePackageModel package;
  final double? displayPrice;
  final bool isQuoteLoading;
  final String? selectedPaymentMethod;
  final TextEditingController paymentMobileController;
  final bool isSubmitting;
  final ValueChanged<String> onPaymentSelected;
  final ValueChanged<String> onPaymentMobileChanged;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) {
    final fallback = double.tryParse(package.price.trim()) ?? 0;
    final finalPrice = displayPrice ?? fallback;
    final amount = 'PKR ${finalPrice.toStringAsFixed(2)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomText(
          'Checkout',
          fontSize: context.font.extraLarge,
          fontWeight: FontWeight.w800,
        ),
        6.vGap,
        CustomText(
          'Review the inspection charges and select your payment method.',
          color: context.color.textLightColor,
          height: 1.4,
        ),
        18.vGap,

        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: context.color.secondaryColor,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: context.color.borderColor),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomText(
                package.name,
                fontWeight: FontWeight.w700,
                fontSize: context.font.large,
              ),
              14.vGap,
              Row(
                children: [
                  Expanded(
                    child: CustomText(
                      'Service Charges',
                      color: context.color.textLightColor,
                    ),
                  ),
                  isQuoteLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : CustomText(
                          amount,
                          fontWeight: FontWeight.w800,
                          fontSize: context.font.large,
                        ),
                ],
              ),
            ],
          ),
        ),

        22.vGap,

        CustomText(
          'Payment Method',
          fontWeight: FontWeight.w700,
          fontSize: context.font.large,
        ),

        12.vGap,

        _InspectionPaymentOption(
          title: 'Manual Bank Transfer',
          subtitle:
              'Send payment to the provided CA HUBB account and upload payment proof for approval',
          icon: Icons.qr_code_2_rounded,
          value: 'bankTransfer',
          selectedValue: selectedPaymentMethod,
          onTap: onPaymentSelected,
        ),
        14.vGap,

        CustomText(
          'Your request will remain pending until CA HUBB verifies your payment proof.',
          textAlign: TextAlign.center,
          fontSize: context.font.small,
          color: context.color.textLightColor,
        ),
      ],
    );
  }
}

class _InspectionPaymentOption extends StatelessWidget {
  const _InspectionPaymentOption({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.selectedValue,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String value;
  final String? selectedValue;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    final selected = selectedValue == value;

    return InkWell(
      onTap: () => onTap(value),
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: context.color.secondaryColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? serviceSelectionColor(context)
                : context.color.borderColor,
            width: selected ? 1.8 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected
                  ? serviceSelectionColor(context)
                  : context.color.textLightColor,
            ),
            12.hGap,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CustomText(title, fontWeight: FontWeight.w700),
                  4.vGap,
                  CustomText(
                    subtitle,
                    fontSize: context.font.small,
                    color: context.color.textLightColor,
                  ),
                ],
              ),
            ),
            Icon(
              selected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: selected
                  ? serviceSelectionColor(context)
                  : context.color.textLightColor,
            ),
          ],
        ),
      ),
    );
  }
}
