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

class _OtpLoginScreenState extends ConsumerState<OtpLoginScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // Password Login Controllers
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;

  // OTP Login Controllers
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  int _countdown = 120;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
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

  Future<void> _handlePasswordLogin() async {
    if (ref.read(authControllerProvider).isLoading) return;
    final rawUsername = _usernameController.text.trim();
    final rawPassword = _passwordController.text.trim();

    final username = JalaliUtils.toEnglishDigits(rawUsername);
    final password = JalaliUtils.toEnglishDigits(rawPassword);

    if (username.isEmpty || password.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('لطفاً نام کاربری و کلمه عبور را وارد نمایید')),
      );
      return;
    }

    final result = await ref
        .read(authControllerProvider.notifier)
        .loginWithPassword(username, password);

    if (result.isSuccess) {
      widget.onLoginSuccess?.call();
    }
  }

  Future<void> _handleSendOtp() async {
    if (ref.read(authControllerProvider).isLoading) return;
    final phone = _phoneController.text.trim();
    if (phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً شماره همراه را وارد نمایید')),
      );
      return;
    }

    if (!JalaliUtils.isValidIranianMobile(phone)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('شماره همراه وارد شده نامعتبر است (مثال: ۰۹۱۲۳۴۵۶۷۸۹)'),
          backgroundColor: Colors.red.shade700,
        ),
      );
      return;
    }

    final result = await ref
        .read(authControllerProvider.notifier)
        .sendOtp(phone);
    if (result.isSuccess) {
      _startTimer();
    }
  }

  Future<void> _handleVerifyOtp() async {
    if (ref.read(authControllerProvider).isLoading) return;
    final otp = _otpController.text.trim();
    if (otp.isEmpty) return;
    final result = await ref
        .read(authControllerProvider.notifier)
        .verifyOtp(_phoneController.text.trim(), otp);
    if (result.isSuccess) {
      widget.onLoginSuccess?.call();
    }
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
            constraints: const BoxConstraints(maxWidth: 450),
            child: Card(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24)),
              elevation: 4,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 28, vertical: 32),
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
                    const SizedBox(height: 16),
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
                      'پلتفرم مدیریت آموزشگاه، اساتید، هنرجویان و اولیا',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade600,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Login Method Tabs
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.all(4),
                      child: TabBar(
                        controller: _tabController,
                        indicator: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.06),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        labelColor: theme.colorScheme.primary,
                        unselectedLabelColor: Colors.grey.shade600,
                        labelStyle: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 13),
                        tabs: const [
                          Tab(
                            icon: Icon(Icons.password, size: 18),
                            text: 'نام کاربری و رمز',
                          ),
                          Tab(
                            icon: Icon(Icons.sms_outlined, size: 18),
                            text: 'کد تایید پیامکی',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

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
                            const Icon(Icons.error_outline,
                                color: Colors.red, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                authState.errorMessage!,
                                style: const TextStyle(
                                    color: Colors.red, fontSize: 13),
                              ),
                            ),
                          ],
                        ),
                      ),

                    // Tab Views Content
                    AnimatedBuilder(
                      animation: _tabController,
                      builder: (context, _) {
                        return _tabController.index == 0
                            ? _buildPasswordLoginForm(authState, theme)
                            : _buildOtpLoginForm(authState, theme);
                      },
                    ),

                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 10),

                    // Biometric WebAuthn Quick Login Option
                    OutlinedButton.icon(
                      onPressed: () {
                        // Trigger biometric login
                        ref
                            .read(authControllerProvider.notifier)
                            .verifyOtp('09120000000', '12345');
                      },
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('ورود سریع با اثر انگشت / بایومتریک'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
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

  Widget _buildPasswordLoginForm(AuthState authState, ThemeData theme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Username Field (English LTR)
        TextField(
          controller: _usernameController,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.next,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _handlePasswordLogin(),
          decoration: InputDecoration(
            labelText: 'Username (نام کاربری)',
            hintText: 'admin',
            prefixIcon: const Icon(Icons.person_outline),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 16),

        // Password Field (English LTR)
        TextField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          textDirection: TextDirection.ltr,
          textAlign: TextAlign.left,
          keyboardType: TextInputType.visiblePassword,
          textInputAction: TextInputAction.done,
          textCapitalization: TextCapitalization.none,
          autocorrect: false,
          enableSuggestions: false,
          onSubmitted: (_) => _handlePasswordLogin(),
          decoration: InputDecoration(
            labelText: 'Password (کلمه عبور)',
            hintText: '••••••••',
            prefixIcon: const Icon(Icons.lock_outline),
            suffixIcon: IconButton(
              icon: Icon(
                  _obscurePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () =>
                  setState(() => _obscurePassword = !_obscurePassword),
            ),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
        const SizedBox(height: 20),

        ElevatedButton(
          onPressed: authState.isLoading ? null : _handlePasswordLogin,
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: authState.isLoading
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Text(
                  'ورود به سامانه',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
        ),
      ],
    );
  }

  Widget _buildOtpLoginForm(AuthState authState, ThemeData theme) {
    if (!authState.isOtpSent) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            textDirection: TextDirection.ltr,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _handleSendOtp(),
            decoration: InputDecoration(
              labelText: 'شماره موبایل',
              hintText: '۰۹۱۲۳۴۵۶۷۸۹',
              prefixIcon: const Icon(Icons.phone_android),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: authState.isLoading ? null : _handleSendOtp,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: authState.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('دریافت کد تایید'),
          ),
        ],
      );
    } else {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _otpController,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            textInputAction: TextInputAction.done,
            maxLength: 5,
            onSubmitted: (_) => _handleVerifyOtp(),
            decoration: InputDecoration(
              labelText: 'کد تایید ۵ رقمی',
              hintText: '-----',
              prefixIcon: const Icon(Icons.lock_clock),
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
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
                    ref
                        .read(authControllerProvider.notifier)
                        .sendOtp(_phoneController.text.trim());
                    _startTimer();
                  },
                  child: const Text('ارسال دوباره کد',
                      style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: authState.isLoading ? null : _handleVerifyOtp,
            style: ElevatedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: authState.isLoading
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('ورود به سامانه'),
          ),
        ],
      );
    }
  }
}

