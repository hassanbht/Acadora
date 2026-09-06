import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/auth_controller.dart';

class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

final obscureOldPasswordProvider = StateProvider.autoDispose<bool>((ref) => true);
final obscureNewPasswordProvider = StateProvider.autoDispose<bool>((ref) => true);
final obscureConfirmPasswordProvider = StateProvider.autoDispose<bool>((ref) => true);

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  @override
  void dispose() {
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final oldPass = _oldPasswordController.text.trim();
    final newPass = _newPasswordController.text.trim();

    final result = await ref.read(authControllerProvider.notifier).changePassword(oldPass, newPass);

    if (mounted) {
      if (result.isSuccess) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white),
                SizedBox(width: 8),
                Text('رمز عبور شما با موفقیت تغییر یافت.'),
              ],
            ),
            backgroundColor: Color(0xFF0D9488),
          ),
        );
        Navigator.pop(context);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.error.message),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final obscureOld = ref.watch(obscureOldPasswordProvider);
    final obscureNew = ref.watch(obscureNewPasswordProvider);
    final obscureConfirm = ref.watch(obscureConfirmPasswordProvider);
    final theme = Theme.of(context);
    final user = authState.session?.user;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تغییر کلمه عبور'),
        elevation: 1,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              elevation: 3,
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header Icon & Title
                      Center(
                        child: Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withOpacity(0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.lock_reset_rounded,
                            size: 40,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'امنیت حساب کاربری',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user != null
                            ? 'کاربر: ${user.fullName} (${user.phoneNumber.isNotEmpty ? user.phoneNumber : user.userId})'
                            : 'لطفاً رمز عبور فعلی و جدید خود را وارد نمایید.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey.shade600),
                      ),
                      const SizedBox(height: 24),

                      if (authState.isInitialPassword)
                        Container(
                          padding: const EdgeInsets.all(12),
                          margin: const EdgeInsets.only(bottom: 20),
                          decoration: BoxDecoration(
                            color: Colors.amber.shade50,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.amber.shade300),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline, color: Colors.amber.shade900, size: 22),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'شما در حال حاضر با «رمز عبور اولیه» وارد شده‌اید. جهت ارتقای امنیت حساب، رمز خود را تغییر دهید.',
                                  style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                                ),
                              ),
                            ],
                          ),
                        ),

                      // Current Password Field
                      TextFormField(
                        controller: _oldPasswordController,
                        obscureText: obscureOld,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: 'رمز عبور فعلی',
                          prefixIcon: const Icon(Icons.password),
                          suffixIcon: IconButton(
                            icon: Icon(obscureOld ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => ref.read(obscureOldPasswordProvider.notifier).state = !obscureOld,
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                             return 'رمز عبور فعلی را وارد نمایید';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      // New Password Field
                      TextFormField(
                        controller: _newPasswordController,
                        obscureText: obscureNew,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: 'رمز عبور جدید',
                          prefixIcon: const Icon(Icons.lock_outline),
                          suffixIcon: IconButton(
                            icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => ref.read(obscureNewPasswordProvider.notifier).state = !obscureNew,
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        validator: (val) {
                          if (val == null || val.trim().isEmpty) {
                            return 'رمز عبور جدید را وارد نمایید';
                          }
                          if (val.trim().length < 4) {
                            return 'رمز عبور جدید باید حداقل ۴ کاراکتر باشد';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 18),

                      // Confirm Password Field
                      TextFormField(
                        controller: _confirmPasswordController,
                        obscureText: obscureConfirm,
                        textDirection: TextDirection.ltr,
                        decoration: InputDecoration(
                          labelText: 'تکرار رمز عبور جدید',
                          prefixIcon: const Icon(Icons.lock_clock_outlined),
                          suffixIcon: IconButton(
                            icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                            onPressed: () => ref.read(obscureConfirmPasswordProvider.notifier).state = !obscureConfirm,
                          ),
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        validator: (val) {
                          if (val != _newPasswordController.text) {
                            return 'تکرار رمز عبور با رمز جدید همخوانی ندارد';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 28),

                      // Submit Button
                      ElevatedButton(
                        onPressed: authState.isLoading ? null : _submit,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                        child: authState.isLoading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : const Text(
                                'ثبت و ذخیره رمز جدید',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
