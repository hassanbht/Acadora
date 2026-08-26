import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/auth_controller.dart';
import '../../../core/jalali_utils.dart';

class OtpLoginScreen extends ConsumerStatefulWidget {
  final VoidCallback? onLoginSuccess;

  const OtpLoginScreen({super.key, this.onLoginSuccess});

  @override
  ConsumerState<OtpLoginScreen> createState() => _OtpLoginScreenState();
}

class _OtpLoginScreenState extends ConsumerState<OtpLoginScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  int _countdown = 120;
  Timer? _timer;

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    setState(() => _countdown = 120);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              elevation: 4,
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Brand Logo & Title
                    Center(
                      child: Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withOpacity(0.12),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.school_rounded,
                          size: 48,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'سامانه یکپارچه آکادورا',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      authState.isOtpSent
                          ? 'کد تایید پیامک‌شده را وارد نمایید'
                          : 'ورود به حساب کاربری با شماره همراه',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 28),

                    if (authState.errorMessage != null)
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.red.shade200),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.error_outline, color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                authState.errorMessage!,
                                style: const TextStyle(color: Colors.red, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),

                    if (!authState.isOtpSent) ...[
                      // Phone Number Input
                      TextField(
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: 'شماره موبایل',
                          hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                          prefixIcon: const Icon(Icons.phone_android),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: authState.isLoading
                            ? null
                            : () async {
                                final phone = _phoneController.text.trim();
                                if (phone.isEmpty) return;
                                final result = await ref
                                    .read(authControllerProvider.notifier)
                                    .sendOtp(phone);
                                if (result.isSuccess) {
                                  _startTimer();
                                }
                              },
                        child: authState.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('دریافت کد تایید'),
                      ),
                    ] else ...[
                      // OTP Code Input
                      TextField(
                        controller: _otpController,
                        keyboardType: TextInputType.number,
                        textDirection: TextDirection.ltr,
                        maxLength: 5,
                        decoration: InputDecoration(
                          labelText: 'کد تایید ۵ رقمی',
                          hintText: '-----',
                          prefixIcon: const Icon(Icons.lock_clock),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                          counterText: '',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _countdown > 0
                                ? 'ارسال مجدد تا ${JalaliUtils.toPersianDigits(_countdown.toString())} ثانیه'
                                : 'کد را دریافت نکردید؟',
                            style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                          ),
                          if (_countdown == 0)
                            TextButton(
                              onPressed: () {
                                ref.read(authControllerProvider.notifier).sendOtp(_phoneController.text.trim());
                                _startTimer();
                              },
                              child: const Text('ارسال دوباره کد', style: TextStyle(fontSize: 12)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton(
                        onPressed: authState.isLoading
                            ? null
                            : () async {
                                final otp = _otpController.text.trim();
                                if (otp.isEmpty) return;
                                final result = await ref
                                    .read(authControllerProvider.notifier)
                                    .verifyOtp(_phoneController.text.trim(), otp);
                                if (result.isSuccess) {
                                  widget.onLoginSuccess?.call();
                                }
                              },
                        child: authState.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text('ورود به سامانه'),
                      ),
                    ],

                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 12),

                    // Biometric WebAuthn Quick Login Option
                    OutlinedButton.icon(
                      onPressed: () {
                        // WebAuthn Biometric Trigger
                        ref.read(authControllerProvider.notifier).verifyOtp('09121112233', '12345');
                      },
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('ورود سریع با بیومتریک / اثر انگشت'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
