import 'package:flutter/material.dart';

import '../../../core/theme/nexora_colors.dart';
import '../../../core/validation/input_validators.dart';
import '../../../core/widgets/nexora_logo.dart';
import '../domain/auth_models.dart';
import 'login_screen.dart';

/// Account creation screen with password strength and privacy strip.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key, required this.authRepository});

  final AuthRepository authRepository;

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  int _passwordStrength(String value) {
    if (value.isEmpty) return 0;
    if (value.length < 8) return 1;
    var score = 1;
    final hasLower = RegExp('[a-z]').hasMatch(value);
    final hasUpper = RegExp('[A-Z]').hasMatch(value);
    final hasDigit = RegExp('[0-9]').hasMatch(value);
    final hasSymbol = RegExp('[^A-Za-z0-9]').hasMatch(value);
    if ((hasLower && hasUpper) || hasDigit) score++;
    if (value.length >= 12 || hasSymbol) score++;
    if (score > 3) return 3;
    return score;
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false) || _submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.authRepository.signUp(
        displayName: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
      );
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to create account right now.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strength = _passwordStrength(_passwordController.text);

    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const NexoraLogo(size: 32),
                    const SizedBox(width: 8),
                    Text(
                      'NEXORA.',
                      style: TextStyle(
                        fontFamily: 'NexoraPoster',
                        color: context.palette.textPrimary,
                        fontSize: 25,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Create account',
                  style: TextStyle(
                    color: context.palette.textPrimary,
                    fontFamily: 'NexoraEditorial',
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                    height: 1.13,
                    letterSpacing: -0.8,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Start privately — discovery stays off until you enable it.',
                  style: TextStyle(
                    color: context.palette.textSecondary,
                    fontSize: 14,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _nameController,
                  textInputAction: TextInputAction.next,
                  validator: InputValidators.displayName,
                  decoration: InputDecoration(
                    labelText: 'Full Name',
                    hintText: 'Your display name',
                    prefixIcon: Icon(
                      Icons.person_outline_rounded,
                      size: 20,
                      color: context.palette.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  validator: InputValidators.email,
                  decoration: InputDecoration(
                    labelText: 'Email',
                    hintText: 'you@example.com',
                    prefixIcon: Icon(
                      Icons.mail_outline_rounded,
                      size: 20,
                      color: context.palette.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  validator: InputValidators.password,
                  onChanged: (_) => setState(() {}),
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    hintText: '8+ characters',
                    prefixIcon: Icon(
                      Icons.lock_outline_rounded,
                      size: 20,
                      color: context.palette.textMuted,
                    ),
                    suffixIcon: IconButton(
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                      color: context.palette.textMuted,
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                        size: 20,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _PasswordStrengthBar(strength: strength),
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: context.palette.bgSurface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: context.palette.borderSubtle),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.shield_outlined,
                          size: 16,
                          color: context.palette.textSecondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Your email is never shown on your public profile.',
                          style: TextStyle(
                            color: context.palette.textSecondary,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: context.palette.error.withOpacity(0.10),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: context.palette.error.withOpacity(0.28),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 1),
                          child: Icon(
                            Icons.error_outline_rounded,
                            size: 16,
                            color: context.palette.error,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: context.palette.error,
                              fontSize: 13,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                  ),
                  onPressed: _submitting ? null : _submit,
                  child: _submitting
                      ? SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: context.palette.bgSurface,
                          ),
                        )
                      : const Text('Create Account'),
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      'Already have an account?',
                      style: TextStyle(
                        color: context.palette.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).pushReplacement(
                          MaterialPageRoute<void>(
                            builder: (_) => LoginScreen(
                              authRepository: widget.authRepository,
                            ),
                          ),
                        );
                      },
                      child: const Text('Log in'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PasswordStrengthBar extends StatelessWidget {
  const _PasswordStrengthBar({required this.strength});

  final int strength;

  @override
  Widget build(BuildContext context) {
    final Color activeColor = switch (strength) {
      1 => context.palette.error,
      2 => context.palette.warning,
      3 => context.palette.success,
      _ => context.palette.borderSubtle,
    };
    final String label = switch (strength) {
      1 => 'Weak',
      2 => 'Fair',
      3 => 'Strong',
      _ => '8+ characters',
    };

    return Row(
      children: [
        Expanded(
          child: Row(
            children: List.generate(3, (index) {
              final filled = index < strength;
              return Expanded(
                child: Container(
                  height: 3,
                  margin: EdgeInsets.only(right: index < 2 ? 4 : 0),
                  decoration: BoxDecoration(
                    color: filled ? activeColor : context.palette.borderSubtle,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            color: strength == 0 ? context.palette.textMuted : activeColor,
            fontSize: 11,
            fontWeight: FontWeight.w500,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
