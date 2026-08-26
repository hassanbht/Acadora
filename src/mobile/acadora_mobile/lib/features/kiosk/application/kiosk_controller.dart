import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/kiosk_repository.dart';
import '../../../core/result.dart';

class KioskState {
  final bool isScanning;
  final KioskScanResultModel? lastScanResult;
  final String? errorMessage;
  final bool isPickupConfirmed;
  final List<KioskScanResultModel> recentScans;

  const KioskState({
    this.isScanning = false,
    this.lastScanResult,
    this.errorMessage,
    this.isPickupConfirmed = false,
    this.recentScans = const [],
  });

  KioskState copyWith({
    bool? isScanning,
    KioskScanResultModel? lastScanResult,
    String? errorMessage,
    bool? isPickupConfirmed,
    List<KioskScanResultModel>? recentScans,
  }) {
    return KioskState(
      isScanning: isScanning ?? this.isScanning,
      lastScanResult: lastScanResult ?? this.lastScanResult,
      errorMessage: errorMessage,
      isPickupConfirmed: isPickupConfirmed ?? this.isPickupConfirmed,
      recentScans: recentScans ?? this.recentScans,
    );
  }
}

final kioskControllerProvider = StateNotifierProvider<KioskController, KioskState>((ref) {
  final repository = ref.watch(kioskRepositoryProvider);
  return KioskController(repository);
});

class KioskController extends StateNotifier<KioskState> {
  final KioskRepository _repository;

  KioskController(this._repository) : super(const KioskState());

  Future<void> scanQrCode(String qrPayload) async {
    state = state.copyWith(isScanning: true, errorMessage: null);

    final result = await _repository.processQrScan(qrPayload);

    if (result.isSuccess) {
      final scanResult = result.value;
      final updatedHistory = List<KioskScanResultModel>.from(state.recentScans)..insert(0, scanResult);

      state = state.copyWith(
        isScanning: false,
        lastScanResult: scanResult,
        isPickupConfirmed: false,
        recentScans: updatedHistory.take(10).toList(),
      );
    } else {
      state = state.copyWith(isScanning: false, errorMessage: result.error.message);
    }
  }

  Future<Result<bool>> confirmPickup(String pickupPersonId) async {
    if (state.lastScanResult == null) {
      return Result.failure(AppError(code: 'no_scan', message: 'اطلاعات اسکن موجود نیست'));
    }

    final result = await _repository.confirmChildPickup(
      state.lastScanResult!.studentId,
      pickupPersonId,
    );

    if (result.isSuccess) {
      state = state.copyWith(isPickupConfirmed: true);
    }

    return result;
  }

  void resetScanner() {
    state = state.copyWith(lastScanResult: null, isPickupConfirmed: false);
  }
}
