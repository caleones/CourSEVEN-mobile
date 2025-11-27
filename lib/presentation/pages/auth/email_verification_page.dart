import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/auth/auth_provider.dart';
import '../../providers/theme/theme_provider.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common/common.dart';

import '../home/home_page.dart';

class EmailVerificationPage extends ConsumerStatefulWidget {
  final String email;
  final String password;
  final String firstName;
  final String lastName;
  final String username;
  final bool keepLoggedIn;

  const EmailVerificationPage({
    super.key,
    required this.email,
    required this.password,
    required this.firstName,
    required this.lastName,
    required this.username,
    this.keepLoggedIn = false,
  });

  @override
  ConsumerState<EmailVerificationPage> createState() =>
      _EmailVerificationPageState();
}

class _EmailVerificationPageState extends ConsumerState<EmailVerificationPage> {
  static const _verificationTimeoutSeconds = 300;
  static const _resendDelaySeconds = 30;

  final _codeControllers = List.generate(6, (_) => TextEditingController());
  final _focusNodes = List.generate(6, (_) => FocusNode());

  late Timer _timer;
  int _secondsLeft = _verificationTimeoutSeconds;
  bool _canResend = false;
  bool _isVerifying = false;
  bool _isResending = false;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        }
        if (!_canResend &&
            _verificationTimeoutSeconds - _secondsLeft >= _resendDelaySeconds) {
          _canResend = true;
        }
      });
      if (_secondsLeft <= 0) {
        timer.cancel();
      }
    });
  }

  String get _formattedTime {
    final minutes = _secondsLeft ~/ 60;
    final seconds = _secondsLeft % 60;
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _timer.cancel();
    for (final controller in _codeControllers) {
      controller.dispose();
    }
    for (final node in _focusNodes) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _verifyCode() async {
    final code = _codeControllers.map((c) => c.text.trim()).join();
    if (code.length != 6) {
      _showSnack('Ingresa los 6 dígitos del código');
      return;
    }
    setState(() {
      _isVerifying = true;
    });

    final authNotifier = ref.read(authNotifierProvider.notifier);
    final success = await authNotifier.verifyEmailCode(
      email: widget.email,
      code: code,
    );

    if (!mounted) return;

    setState(() {
      _isVerifying = false;
    });

    if (!success) {
      _showSnack('El código no es válido. Intenta nuevamente.', isError: true);
      _clearCode();
      return;
    }

    final profileCreated = await authNotifier.ensureUserProfileRecord(
      email: widget.email,
      password: widget.password,
      firstName: widget.firstName,
      lastName: widget.lastName,
      username: widget.username,
    );

    if (!profileCreated) {
      _showSnack(
        'Verificamos tu correo pero no pudimos preparar tu perfil. Intenta de nuevo.',
        isError: true,
      );
      return;
    }
    final loginOk = await authNotifier.login(
      identifier: widget.email,
      password: widget.password,
      keepLoggedIn: widget.keepLoggedIn,
    );

    if (!mounted) return;

    if (loginOk) {
      _showSnack('¡Correo verificado! Te estamos llevando al home.');
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const HomePage()),
        (_) => false,
      );
    } else {
      _showSnack('Verificamos el correo pero el login falló.', isError: true);
    }
  }

  Future<void> _resendCode() async {
    if (!_canResend || _isResending) return;
    setState(() {
      _isResending = true;
    });

    final authNotifier = ref.read(authNotifierProvider.notifier);
    final success = await authNotifier.resendVerificationCode(
      email: widget.email,
      password: widget.password,
      firstName: widget.firstName,
      lastName: widget.lastName,
    );

    if (!mounted) return;

    setState(() {
      _isResending = false;
      _secondsLeft = _verificationTimeoutSeconds;
      _canResend = false;
    });

    if (success) {
      _showSnack('Enviamos un nuevo código a tu correo.');
    } else {
      _showSnack('No pudimos reenviar el código. Intenta más tarde.',
          isError: true);
    }
  }

  void _clearCode() {
    for (final controller in _codeControllers) {
      controller.clear();
    }
    _focusNodes.first.requestFocus();
  }

  void _handleDigitChanged(int index, String value) {
    final trimmed = value.trim();
    if (trimmed.isNotEmpty && index < 5) {
      _focusNodes[index + 1].requestFocus();
    } else if (trimmed.isEmpty && index > 0) {
      _focusNodes[index - 1].requestFocus();
    } else if (trimmed.isNotEmpty && index == 5) {
      _focusNodes[index].unfocus();
    }
    _attemptAutoSubmit();
  }

  void _attemptAutoSubmit() {
    final code = _codeControllers.map((c) => c.text.trim()).join();
    if (code.length == 6 && !_isVerifying) {
      _verifyCode();
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? Colors.redAccent
            : AppTheme.goldAccent.withValues(alpha: 0.9),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDarkMode = ref.watch(themeNotifierProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      body: StarryBackground(
        isDarkMode: isDarkMode,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final minHeight =
                  constraints.maxHeight.isFinite ? constraints.maxHeight : null;

              Widget content = Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_ios,
                            color: AppTheme.goldAccent),
                      ),
                      const Spacer(),
                      const ThemeToggleWidget(),
                    ],
                  ),
                  const SizedBox(height: 32),
                  _buildHeader(),
                  const SizedBox(height: 32),
                  _buildCodeInputs(),
                  const SizedBox(height: 24),
                  _buildTimer(),
                  if (_isVerifying) ...[
                    const SizedBox(height: 24),
                    _buildVerifyingIndicator(),
                  ],
                  const SizedBox(height: 24),
                  _buildResendButton(),
                ],
              );

              if (minHeight != null) {
                content = ConstrainedBox(
                  constraints: BoxConstraints(minHeight: minHeight),
                  child: content,
                );
              }

              return Padding(
                padding: const EdgeInsets.all(24),
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EdgeInsets.only(bottom: bottomInset + 24),
                  child: content,
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Column(
      children: [
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            color: AppTheme.goldAccent.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(40),
            border: Border.all(color: AppTheme.goldAccent),
          ),
          child: const Icon(Icons.mark_email_read,
              color: AppTheme.goldAccent, size: 36),
        ),
        const SizedBox(height: 24),
        Text(
          'Revisa tu correo',
          style: Theme.of(context)
              .textTheme
              .headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 12),
        Text(
          'Enviamos un código de 6 dígitos a ${widget.email}.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context)
                    .textTheme
                    .bodyLarge
                    ?.color
                    ?.withValues(alpha: 0.75),
              ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        Text(
          'Es posible que llegue a la carpeta de spam.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.color
                    ?.withValues(alpha: 0.6),
              ),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildCodeInputs() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: List.generate(6, (index) {
        return SizedBox(
          width: 50,
          child: TextField(
            controller: _codeControllers[index],
            focusNode: _focusNodes[index],
            enabled: !_isVerifying,
            maxLength: 1,
            textAlign: TextAlign.center,
            keyboardType: TextInputType.number,
            style: Theme.of(context).textTheme.headlineSmall,
            decoration: InputDecoration(
              counterText: '',
              filled: true,
              fillColor:
                  Theme.of(context).colorScheme.surface.withValues(alpha: 0.7),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: Theme.of(context)
                      .colorScheme
                      .primary
                      .withValues(alpha: 0.3),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide:
                    const BorderSide(color: AppTheme.goldAccent, width: 2),
              ),
            ),
            onChanged: (value) => _handleDigitChanged(index, value),
          ),
        );
      }),
    );
  }

  Widget _buildVerifyingIndicator() {
    return Column(
      children: [
        const SizedBox(
          height: 32,
          width: 32,
          child: CircularProgressIndicator(color: AppTheme.goldAccent),
        ),
        const SizedBox(height: 12),
        Text(
          'Verificando tu cuenta... esto puede tardar unos segundos.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.color
                    ?.withValues(alpha: 0.7),
              ),
        ),
      ],
    );
  }

  Widget _buildResendButton() {
    return Column(
      children: [
        TextButton.icon(
          onPressed: _canResend && !_isResending ? _resendCode : null,
          icon: _isResending
              ? const SizedBox(
                  height: 16,
                  width: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.refresh, color: AppTheme.goldAccent),
          label: Text(
            _canResend ? 'Reenviar código' : 'Disponible en $_formattedTime',
            style: TextStyle(
              color: _canResend
                  ? AppTheme.goldAccent
                  : Theme.of(context)
                      .textTheme
                      .bodyMedium
                      ?.color
                      ?.withValues(alpha: 0.5),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Aplicamos el código automáticamente al ingresar el sexto dígito.',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.color
                    ?.withValues(alpha: 0.7),
              ),
        ),
      ],
    );
  }

  Widget _buildTimer() {
    return Column(
      children: [
        Text(
          'El código expira en $_formattedTime',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context)
                    .textTheme
                    .bodyMedium
                    ?.color
                    ?.withValues(alpha: 0.7),
              ),
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: _secondsLeft / _verificationTimeoutSeconds,
          backgroundColor:
              Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.1),
          color: AppTheme.goldAccent,
        ),
      ],
    );
  }
}
