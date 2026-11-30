import 'dart:async';
import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/alerts.dart';
import '../../core/theme.dart';
import '../../core/validation.dart';
import '../../core/widgets.dart';
import '../../data/api_client.dart';
import '../../data/backend_repository.dart';
import '../../data/models.dart';
import '../../data/store.dart';
import '../access/access_widgets.dart';
import '../operations/record_management.dart';

Future<void> _downloadReport(
  BuildContext context, {
  required String path,
  required String format,
}) async {
  try {
    final file = await BackendRepository().download(
      path,
      queryParameters: {'formato': format},
    );
    if (!context.mounted) return;
    final filename = file.filename.split(RegExp(r'[/\\]')).last;
    final dot = filename.lastIndexOf('.');
    final extension = dot > 0 ? filename.substring(dot + 1) : format;
    final name = dot > 0 ? filename.substring(0, dot) : filename;
    final mimeType = switch (format) {
      'pdf' => MimeType.pdf,
      'xlsx' => MimeType.microsoftExcel,
      'csv' => MimeType.csv,
      _ => MimeType.other,
    };
    try {
      await FileSaver.instance.saveToDownloads(
        name: name,
        bytes: file.bytes,
        fileExtension: extension,
        mimeType: mimeType,
      );
    } on UnsupportedError {
      await FileSaver.instance.saveFile(
        name: name,
        bytes: file.bytes,
        fileExtension: extension,
        mimeType: mimeType,
      );
    }
    if (context.mounted) {
      mostrarExito(context, 'Reporte guardado en Descargas ($name.$extension).');
    }
  } on ApiException catch (error) {
    if (context.mounted) {
      mostrarAlertaError(context, error.message);
    }
  } on PlatformException catch (error) {
    if (context.mounted) {
      mostrarAlertaError(context, error.message ?? 'No se pudo guardar el reporte.');
    }
  }
}

Future<void> _confirmSignOut(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: const Text('Cerrar sesión'),
          content: const Text('¿Quieres salir de tu cuenta?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Cerrar sesión'),
            ),
          ],
        ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await context.read<AppStore>().signOut();
  } on ApiException catch (error) {
    if (context.mounted) {
      mostrarAlertaError(context, error.message);
    }
  } finally {
    if (context.mounted) context.go('/login');
  }
}

Future<void> _deleteResource(
  BuildContext context,
  AppStore store, {
  required String path,
  required String label,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text('Eliminar $label'),
          content: const Text(
            'Esta acción dará de baja el registro. Si tiene información asociada, el servidor puede impedirlo.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar'),
            ),
          ],
        ),
  );
  if (confirmed != true) return;
  try {
    await store.deleteResource(path);
    if (!context.mounted) return;
    mostrarExito(context, '$label eliminado correctamente.');
  } on ApiException catch (error) {
    if (context.mounted) {
      mostrarAlertaError(context, error.message);
    }
  }
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController controller;
  late final Animation<double> logoOpacity;
  late final Animation<double> titleOpacity;
  late final Animation<double> taglineOpacity;
  late final Animation<double> progressOpacity;
  Timer? timer;

  @override
  void initState() {
    super.initState();
    controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..forward();
    logoOpacity = CurvedAnimation(
      parent: controller,
      curve: const Interval(0, .58, curve: Curves.easeOut),
    );
    titleOpacity = CurvedAnimation(
      parent: controller,
      curve: const Interval(.16, .7, curve: Curves.easeOut),
    );
    taglineOpacity = CurvedAnimation(
      parent: controller,
      curve: const Interval(.3, .84, curve: Curves.easeOut),
    );
    progressOpacity = CurvedAnimation(
      parent: controller,
      curve: const Interval(.46, 1, curve: Curves.easeOut),
    );
    timer = Timer(const Duration(milliseconds: 1000), () {
      if (mounted) context.go('/login');
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ColoredBox(
        color: AppColors.green,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: logoOpacity,
                child: ScaleTransition(
                  scale: Tween<double>(begin: .94, end: 1).animate(
                    CurvedAnimation(
                      parent: controller,
                      curve: Curves.easeOutCubic,
                    ),
                  ),
                  child: Container(
                    width: 112,
                    height: 112,
                    padding: const EdgeInsets.all(12),
                    child: Image.asset(
                      'assets/CultivaLogo.png',
                      semanticLabel: 'Logo de Cultiva+',
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              FadeTransition(
                opacity: titleOpacity,
                child: ScaleTransition(
                  scale: Tween<double>(begin: .96, end: 1).animate(
                    CurvedAnimation(
                      parent: controller,
                      curve: const Interval(
                        .16,
                        .7,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Cultiva+',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              FadeTransition(
                opacity: taglineOpacity,
                child: ScaleTransition(
                  scale: Tween<double>(begin: .96, end: 1).animate(
                    CurvedAnimation(
                      parent: controller,
                      curve: const Interval(
                        .3,
                        .84,
                        curve: Curves.easeOutCubic,
                      ),
                    ),
                  ),
                  child: const Text(
                    'Cada parcela cuenta',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FadeTransition(
                opacity: progressOpacity,
                child: const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({this.initialEmail = '', super.key});

  final String initialEmail;

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final formKey = GlobalKey<FormState>();
  late final emailController = TextEditingController(
    text: widget.initialEmail.trim(),
  );
  final apiClient = ApiClient();
  bool isSubmitting = false;
  String? errorMessage;

  @override
  void dispose() {
    emailController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (isSubmitting || !formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final email = emailController.text.trim().toLowerCase();
    setState(() {
      isSubmitting = true;
      errorMessage = null;
    });
    try {
      await apiClient.dio.post<void>(
        'auth/contrasena/solicitar-recuperacion',
        data: {'correo': email},
        options: Options(extra: {'skipAuthRefresh': true}),
      );
      if (!mounted) return;
      mostrarExito(context, 'Si el correo está registrado, te llegará un código de verificación de 6 dígitos.');
      context.push('/verificar-codigo-contrasena', extra: email);
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = ApiException.fromDio(error).message);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = error.message);
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AccessScaffold(
      compactBrand: true,
      appName: 'Cultiva+',
      onBack: () => context.pop(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Cambiar contraseña',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            'Ingresa el correo de tu cuenta y te enviaremos un código de verificación de 6 dígitos.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  enabled: !isSubmitting,
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    hintText: 'Ej. nombre@rancho.mx',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator:
                      (value) => validateEmailAddress(value, required: true),
                ),
                if (errorMessage != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: isSubmitting ? null : _submit,
                  child: Text(
                    isSubmitting ? 'Enviando código…' : 'Enviar código',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class VerifyRecoveryOtpScreen extends StatefulWidget {
  const VerifyRecoveryOtpScreen({required this.email, super.key});

  final String email;

  @override
  State<VerifyRecoveryOtpScreen> createState() =>
      _VerifyRecoveryOtpScreenState();
}

class _VerifyRecoveryOtpScreenState extends State<VerifyRecoveryOtpScreen> {
  final formKey = GlobalKey<FormState>();
  final otpController = TextEditingController();
  final apiClient = ApiClient();
  Timer? _cooldownTimer;
  int _resendSecondsLeft = 60;
  bool isVerifying = false;
  bool isResending = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _startResendCooldown();
  }

  @override
  void dispose() {
    _cooldownTimer?.cancel();
    otpController.dispose();
    super.dispose();
  }

  void _startResendCooldown() {
    _cooldownTimer?.cancel();
    setState(() => _resendSecondsLeft = 60);
    _cooldownTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_resendSecondsLeft <= 1) {
        timer.cancel();
        setState(() => _resendSecondsLeft = 0);
      } else {
        setState(() => _resendSecondsLeft--);
      }
    });
  }

  Future<void> _verifyCode() async {
    if (isVerifying || !formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      isVerifying = true;
      errorMessage = null;
    });
    try {
      final response = await apiClient.dio.post<Map<String, dynamic>>(
        'auth/contrasena/verificar-codigo',
        data: {
          'correo': widget.email.trim().toLowerCase(),
          'codigo': otpController.text.trim(),
        },
        options: Options(extra: {'skipAuthRefresh': true}),
      );
      final tokenCambio = response.data?['tokenCambio'];
      if (tokenCambio is! String || tokenCambio.trim().isEmpty) {
        throw const ApiException(
          'No se pudo validar el código de verificación. Intenta de nuevo.',
        );
      }
      if (!mounted) return;
      context.pushReplacement(
        '/restablecer-contrasena',
        extra: {
          'email': widget.email.trim().toLowerCase(),
          'resetToken': tokenCambio.trim(),
        },
      );
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = ApiException.fromDio(error).message);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = error.message);
    } finally {
      if (mounted) setState(() => isVerifying = false);
    }
  }

  Future<void> _resendCode() async {
    if (isResending || _resendSecondsLeft > 0) return;
    setState(() {
      isResending = true;
      errorMessage = null;
    });
    try {
      await apiClient.dio.post<void>(
        'auth/contrasena/solicitar-recuperacion',
        data: {'correo': widget.email.trim().toLowerCase()},
        options: Options(extra: {'skipAuthRefresh': true}),
      );
      if (!mounted) return;
      _startResendCooldown();
      mostrarExito(context, 'Solicitamos un nuevo código de verificación para ${widget.email}.');
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = ApiException.fromDio(error).message);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = error.message);
    } finally {
      if (mounted) setState(() => isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cleanEmail = widget.email.trim();
    return AccessScaffold(
      compactBrand: true,
      appName: 'Cultiva+',
      onBack: () => context.pop(),
      child:
          cleanEmail.isEmpty
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const InfoBanner(
                    title: 'Correo requerido',
                    text:
                        'Primero ingresa el correo de tu cuenta para enviarte el código de verificación.',
                    tone: AppColors.amber,
                    icon: Icons.mark_email_unread_outlined,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.go('/recuperar-contrasena'),
                    child: const Text('Ingresar correo'),
                  ),
                ],
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Código de verificación',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Ingresa el código de 6 dígitos que enviamos a $cleanEmail. Revisa también tu carpeta de spam.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  Form(
                    key: formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          enabled: !isVerifying,
                          controller: otpController,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                          ],
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 6,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Código de verificación',
                            hintText: '000000',
                            counterText: '',
                            prefixIcon: Icon(Icons.pin_outlined),
                          ),
                          validator: (value) {
                            if (!RegExp(
                              r'^\d{6}$',
                            ).hasMatch((value ?? '').trim())) {
                              return 'Escribe los 6 dígitos del código recibido.';
                            }
                            return null;
                          },
                        ),
                        if (errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 20),
                        FilledButton(
                          onPressed: isVerifying ? null : _verifyCode,
                          child: Text(
                            isVerifying ? 'Verificando…' : 'Verificar código',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed:
                              isResending || _resendSecondsLeft > 0
                                  ? null
                                  : _resendCode,
                          child: Text(
                            _resendSecondsLeft > 0
                                ? 'Reenviar código en ${_resendSecondsLeft}s'
                                : isResending
                                ? 'Reenviando…'
                                : 'Reenviar código',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
    );
  }
}

class RecoveryPasswordScreen extends StatefulWidget {
  const RecoveryPasswordScreen({
    this.email = '',
    this.resetToken = '',
    super.key,
  });

  final String email;
  final String resetToken;

  @override
  State<RecoveryPasswordScreen> createState() => _RecoveryPasswordScreenState();
}

class _RecoveryPasswordScreenState extends State<RecoveryPasswordScreen> {
  final formKey = GlobalKey<FormState>();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  final apiClient = ApiClient();
  bool showNewPassword = false;
  bool showConfirmPassword = false;
  bool isSaving = false;
  String? errorMessage;

  @override
  void dispose() {
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (isSaving || !formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      isSaving = true;
      errorMessage = null;
    });
    try {
      await apiClient.dio.post<void>(
        'auth/contrasena/restablecer',
        data: {
          'token': widget.resetToken,
          'nuevaContrasena': password.text,
        },
        options: Options(extra: {'skipAuthRefresh': true}),
      );
      if (!mounted) return;
      await apiClient.tokenStorage.clearTokens();
      if (!mounted) return;
      await context.read<AppStore>().signOut();
      if (!mounted) return;
      context.go('/login');
      mostrarExito(context, 'Contraseña actualizada. Ya puedes iniciar sesión.');
    } on DioException catch (error) {
      if (!mounted) return;
      setState(() => errorMessage = ApiException.fromDio(error).message);
    } finally {
      if (mounted) setState(() => isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasVerifiedToken = widget.resetToken.trim().isNotEmpty;
    return AccessScaffold(
      compactBrand: true,
      appName: 'Cultiva+',
      onBack: () => context.pop(),
      child:
          !hasVerifiedToken
              ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const InfoBanner(
                    title: 'Verificación necesaria',
                    text:
                        'Primero debes verificar el código de 6 dígitos enviado a tu correo antes de cambiar la contraseña.',
                    tone: AppColors.amber,
                    icon: Icons.verified_user_outlined,
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => context.go('/recuperar-contrasena'),
                    child: const Text('Solicitar código por correo'),
                  ),
                ],
              )
              : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Nueva contraseña',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.email.isNotEmpty
                        ? 'Código verificado para ${widget.email}. Define tu nueva contraseña para completar el cambio.'
                        : 'Código verificado. Define tu nueva contraseña para completar el cambio.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 24),
                  Form(
                    key: formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextFormField(
                          enabled: !isSaving,
                          controller: password,
                          obscureText: !showNewPassword,
                          decoration: InputDecoration(
                            labelText: 'Nueva contraseña',
                            helperText: 'Mínimo 6 caracteres.',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              tooltip:
                                  showNewPassword
                                      ? 'Ocultar contraseña'
                                      : 'Mostrar contraseña',
                              onPressed:
                                  () => setState(
                                    () => showNewPassword = !showNewPassword,
                                  ),
                              icon: Icon(
                                showNewPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          validator:
                              (value) =>
                                  (value ?? '').length < 6
                                      ? 'La contraseña debe tener al menos 6 caracteres.'
                                      : null,
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          enabled: !isSaving,
                          controller: confirmation,
                          obscureText: !showConfirmPassword,
                          decoration: InputDecoration(
                            labelText: 'Confirmar nueva contraseña',
                            prefixIcon: const Icon(Icons.verified_user_outlined),
                            suffixIcon: IconButton(
                              tooltip:
                                  showConfirmPassword
                                      ? 'Ocultar contraseña'
                                      : 'Mostrar contraseña',
                              onPressed:
                                  () => setState(
                                    () =>
                                        showConfirmPassword =
                                            !showConfirmPassword,
                                  ),
                              icon: Icon(
                                showConfirmPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          validator:
                              (value) =>
                                  value != password.text
                                      ? 'Las contraseñas no coinciden.'
                                      : null,
                        ),
                        if (errorMessage != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            errorMessage!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        FilledButton(
                          onPressed: isSaving ? null : _submit,
                          child: Text(
                            isSaving ? 'Guardando…' : 'Cambiar contraseña',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
    );
  }
}

class _LoginScreenState extends State<LoginScreen> {
  final formKey = GlobalKey<FormState>();
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool showPassword = false;
  bool isLoading = false;
  String? errorMessage;

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (isLoading || !formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      isLoading = true;
      errorMessage = null;
    });
    try {
      final store = context.read<AppStore>();
      await store.signIn(
        email: emailController.text,
        password: passwordController.text,
      );
      if (!mounted) return;
      context.go(store.role == UserRole.capturista ? '/capture' : '/home');
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          errorMessage =
              error.statusCode == 401
                  ? 'Correo o contraseña incorrectos.'
                  : error.message;
        });
      }
    } finally {
      if (mounted && isLoading) {
        setState(() => isLoading = false);
      }
    }
  }

  void _openRecoveryFlow() {
    context.push('/recuperar-contrasena', extra: emailController.text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final visibleError = errorMessage ?? context.watch<AppStore>().startupError;
    return AccessScaffold(
      compactBrand: true,
      appName: 'Cultiva+',
      child: Column(
        children: [
          Text(
            'Iniciar sesión',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 7),
          Text(
            'Ingresa tus credenciales para continuar.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 24),
          Form(
            key: formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  enabled: !isLoading,
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Correo electrónico',
                    hintText: 'Ej. nombre@rancho.mx',
                    prefixIcon: Icon(Icons.mail_outline_rounded),
                  ),
                  validator: (value) {
                    final email = value?.trim() ?? '';
                    if (!RegExp(
                      r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                    ).hasMatch(email)) {
                      return 'Escribe un correo electrónico válido.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  enabled: !isLoading,
                  controller: passwordController,
                  obscureText: !showPassword,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    hintText: '••••••••',
                    prefixIcon: const Icon(Icons.lock_outline_rounded),
                    suffixIcon: IconButton(
                      tooltip:
                          showPassword
                              ? 'Ocultar contraseña'
                              : 'Mostrar contraseña',
                      onPressed:
                          isLoading
                              ? null
                              : () =>
                                  setState(() => showPassword = !showPassword),
                      icon: Icon(
                        showPassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                  ),
                  validator:
                      (value) =>
                          (value ?? '').isEmpty
                              ? 'Escribe tu contraseña.'
                              : null,
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Spacer(),
                    Flexible(
                      child: TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: isLoading ? null : _openRecoveryFlow,
                        child: const Text(
                          '¿Olvidaste tu contraseña?',
                          textAlign: TextAlign.end,
                        ),
                      ),
                    ),
                  ],
                ),
                if (visibleError != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      visibleError,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: isLoading ? null : submit,
                  child:
                      isLoading
                          ? const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 10),
                              Text('Validando...'),
                            ],
                          )
                          : const Text('Entrar'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.center,
            children: [
              Text(
                '¿Aún no tienes cuenta?',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              TextButton(
                onPressed: () => context.push('/company/new'),
                child: const Text('Regístrate'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Usa las credenciales de tu empresa.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

class CompanyFormScreen extends StatefulWidget {
  const CompanyFormScreen({this.apiClient, super.key});

  final ApiClient? apiClient;

  @override
  State<CompanyFormScreen> createState() => _CompanyFormScreenState();
}

class _CompanyFormScreenState extends State<CompanyFormScreen> {
  final formKey = GlobalKey<FormState>();
  final nombreController = TextEditingController();
  final apellidoController = TextEditingController();
  final emailController = TextEditingController();
  final phoneController = TextEditingController();
  final passwordController = TextEditingController();
  final companyController = TextEditingController();
  final legalNameController = TextEditingController();
  final rfcController = TextEditingController();
  final otpController = TextEditingController();
  final addressController = TextEditingController();
  late final apiClient = widget.apiClient ?? ApiClient();
  String plan = '';
  int paso = 1;
  bool showPassword = false;
  bool otpRequested = false;
  bool isSubmitting = false;

  @override
  void dispose() {
    nombreController.dispose();
    apellidoController.dispose();
    emailController.dispose();
    phoneController.dispose();
    passwordController.dispose();
    companyController.dispose();
    legalNameController.dispose();
    rfcController.dispose();
    otpController.dispose();
    addressController.dispose();
    super.dispose();
  }

  String? requiredValue(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Este campo es obligatorio.';
    if (text.length < 3) {
      return 'El nombre comercial debe tener al menos 3 caracteres.';
    }
    return null;
  }

  Map<String, Object?> _registrationBody() {
    return {
      'nombre': companyController.text.trim(),
      if (legalNameController.text.trim().isNotEmpty)
        'razonSocial': legalNameController.text.trim(),
      if (rfcController.text.trim().isNotEmpty)
        'rfc': rfcController.text.trim().toUpperCase(),
      'correo': emailController.text.trim().toLowerCase(),
      if (phoneController.text.trim().isNotEmpty)
        'telefono': phoneController.text.trim(),
      if (addressController.text.trim().isNotEmpty)
        'direccion': addressController.text.trim(),
      'planCodigo': switch (plan) {
        'Básico' => 'BASICO',
        'Profesional' => 'PROFESIONAL',
        _ => 'PRODUCTOR',
      },
      'usuarioNombre': nombreController.text.trim(),
      'usuarioApellido': apellidoController.text.trim(),
      'usuarioCorreo': emailController.text.trim().toLowerCase(),
      'usuarioContrasena': passwordController.text,
      if (phoneController.text.trim().isNotEmpty)
        'usuarioTelefono': phoneController.text.trim(),
    };
  }

  Future<void> submit() async {
    FocusScope.of(context).unfocus();
    if (!formKey.currentState!.validate()) return;
    if (otpRequested && !RegExp(r'^\d{6}$').hasMatch(otpController.text)) {
      mostrarAlertaError(context, 'El código debe tener 6 dígitos.');
      return;
    }

    setState(() => isSubmitting = true);
    final store = context.read<AppStore>();
    try {
      if (!otpRequested) {
        await apiClient.dio.post<void>(
          'empresas/registro/solicitar-codigo',
          data: _registrationBody(),
          options: Options(extra: {'skipAuthRefresh': true}),
        );
        if (!mounted) return;
        setState(() {
          otpRequested = true;
          paso = 3;
        });
        mostrarExito(context, 'Enviamos un código de verificación a tu correo.');
      } else {
        final response = await apiClient.dio.post<Map<String, dynamic>>(
          'empresas/registro/confirmar',
          data: {
            'correo': emailController.text.trim().toLowerCase(),
            'codigo': otpController.text.trim(),
          },
          options: Options(extra: {'skipAuthRefresh': true}),
        );
        final data = response.data;
        final accessToken = data?['accessToken'];
        final refreshToken = data?['refreshToken'];
        if (accessToken is! String || refreshToken is! String) {
          throw const ApiException(
            'El servidor no devolvió los tokens de la nueva cuenta.',
          );
        }
        await apiClient.tokenStorage.saveTokens(
          accessToken: accessToken,
          refreshToken: refreshToken,
        );
        await store.restoreSession();
        if (!store.isAuthenticated) {
          throw ApiException(
            store.startupError ?? 'No se pudo iniciar la sesión creada.',
          );
        }
        if (!mounted) return;
        context.go('/home');
      }
    } on DioException catch (error) {
      if (mounted) {
        final apiError = ApiException.fromDio(error);
        mostrarAlertaError(context, apiError.message);
      }
    } on ApiException catch (error) {
      if (mounted) {
        mostrarAlertaError(context, error.message);
      }
    } finally {
      if (mounted) setState(() => isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AccessScaffold(
      compactBrand: true,
      appName: 'Cultiva+',
      onBack: () => context.go('/login'),
      child: Form(
        key: formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              paso == 2 ? 'Selecciona un plan' : 'Registro empresarial',
              textAlign: TextAlign.center,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Text(
              switch (paso) {
                2 => 'Elige el plan que mejor se adapte a tu empresa.',
                3 => 'Ingresa el código enviado para confirmar tu correo.',
                _ =>
                  'Crea la cuenta de tu empresa y verifica el correo del administrador.',
              },
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 24),
            if (paso == 1) ...[
              const _AccessFormSection('Administrador'),
            TextFormField(
              controller: nombreController,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.givenName],
              decoration: const InputDecoration(labelText: 'Nombre'),
              validator: (value) {
                final nombre = (value ?? '').trim();
                if (nombre.length < 2) return 'Escribe tu nombre.';
                if (nombre.length > 80) {
                  return 'El nombre debe tener máximo 80 caracteres.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: apellidoController,
              textCapitalization: TextCapitalization.words,
              autofillHints: const [AutofillHints.familyName],
              decoration: const InputDecoration(labelText: 'Apellido'),
              validator: (value) {
                final apellido = (value ?? '').trim();
                if (apellido.length < 2) return 'Escribe tu apellido.';
                if (apellido.length > 80) {
                  return 'El apellido debe tener máximo 80 caracteres.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: emailController,
              enabled: !otpRequested,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(
                labelText: 'Correo de administrador y empresa',
              ),
              validator: (value) {
                final email = value?.trim() ?? '';
                if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                  return 'Escribe un correo electrónico válido.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              maxLength: 10,
              autofillHints: const [AutofillHints.telephoneNumber],
              decoration: const InputDecoration(
                labelText: 'Teléfono (opcional)',
              ),
              validator: validatePhoneNumber,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: passwordController,
              obscureText: !showPassword,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: 'Contraseña',
                helperText: 'Mínimo 8 caracteres',
                suffixIcon: IconButton(
                  tooltip:
                      showPassword
                          ? 'Ocultar contraseña'
                          : 'Mostrar contraseña',
                  onPressed: () => setState(() => showPassword = !showPassword),
                  icon: Icon(
                    showPassword
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                  ),
                ),
              ),
              validator:
                  (value) =>
                      (value ?? '').length < 8
                          ? 'Usa al menos 8 caracteres.'
                          : null,
            ),
            const SizedBox(height: 22),
            const _AccessFormSection('Empresa'),
            TextFormField(
              controller: companyController,
              textCapitalization: TextCapitalization.words,
              maxLength: 150,
              decoration: const InputDecoration(labelText: 'Nombre comercial'),
              validator: requiredValue,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: legalNameController,
              textCapitalization: TextCapitalization.words,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Razón social (opcional)',
              ),
              validator: (value) {
                final legalName = (value ?? '').trim();
                if (legalName.isNotEmpty && legalName.length < 3) {
                  return 'Escribe al menos 3 caracteres o deja el campo vacío.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: rfcController,
              textCapitalization: TextCapitalization.characters,
              maxLength: 13,
              decoration: const InputDecoration(
                labelText: 'RFC (opcional)',
                counterText: '',
              ),
              validator: (value) {
                final rfc = (value ?? '').trim().toUpperCase();
                if (rfc.isEmpty) return null;
                if (!RegExp(r'^[A-ZÑ&]{3,4}\d{6}[A-Z0-9]{3}$').hasMatch(rfc)) {
                  return 'Escribe un RFC válido de 12 o 13 caracteres.';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: addressController,
              decoration: const InputDecoration(
                labelText: 'Dirección de la empresa (opcional)',
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                FocusScope.of(context).unfocus();
                if (formKey.currentState!.validate()) {
                  setState(() => paso = 2);
                }
              },
              child: const Text('Siguiente'),
            ),
            ],
            if (paso == 2) ...[
              _PlanSelector(
                plan: plan,
                onSelected: (nombre) => setState(() => plan = nombre),
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: plan.isEmpty || isSubmitting ? null : submit,
                child:
                    isSubmitting
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Text('Seleccionar plan'),
              ),
              TextButton(
                onPressed: () => setState(() => paso = 1),
                child: const Text('Atrás'),
              ),
            ],
            if (paso == 3) ...[
              TextFormField(
                controller: otpController,
                keyboardType: TextInputType.number,
                maxLength: 6,
                decoration: const InputDecoration(
                  labelText: 'Código de verificación',
                  hintText: '000000',
                  counterText: '',
                ),
                validator: (value) {
                  if (!RegExp(r'^\d{6}$').hasMatch(value?.trim() ?? '')) {
                    return 'Ingresa los 6 dígitos enviados por correo.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: isSubmitting ? null : submit,
                child:
                    isSubmitting
                        ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                        : const Text('Verificar y crear cuenta'),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.center,
              children: [
                Text(
                  '¿Ya tienes una cuenta?',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                TextButton(
                  onPressed: () => context.push('/login'),
                  child: const Text('Inicia sesión'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Selector de plan para el paso 2 del registro: tres tarjetas con las
/// características de cada plan y colores distintos por plan.
class _PlanSelector extends StatelessWidget {
  const _PlanSelector({required this.plan, required this.onSelected});

  final String plan;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PlanCard(
          nombre: 'Básico',
          precio: r'$149',
          color: const Color(0xFFD98324),
          pruebaGratis: true,
          seleccionado: plan == 'Básico',
          onTap: () => onSelected('Básico'),
          features: const [
            '1 usuario (Administrador)',
            'Hasta 2 parcelas en 1 predio',
            'Registro diario de actividades, gastos, cosechas, mermas y ventas',
            'Cálculo automático de ganancia acumulada, margen y costo por kilo',
            'Tablero principal de indicadores',
            '1 reporte ejecutivo descargable en PDF por ciclo',
          ],
        ),
        _PlanCard(
          nombre: 'Productor',
          precio: r'$399',
          color: const Color(0xFF2B9964),
          pruebaGratis: false,
          seleccionado: plan == 'Productor',
          onTap: () => onSelected('Productor'),
          features: const [
            'Hasta 5 usuarios',
            'Hasta 10 parcelas',
            'Control de 3 roles (Administrador, Capturista y Contador)',
            'Todo lo incluido en el Plan Básico',
            'Alertas automáticas (gastos atípicos y cuentas por cobrar vencidas)',
            'Comparativo de rentabilidad entre ciclos y parcelas',
            'Reportes ejecutivos ilimitados en PDF y Excel',
          ],
        ),
        _PlanCard(
          nombre: 'Profesional',
          precio: r'$899',
          color: const Color(0xFF4662A8),
          pruebaGratis: false,
          seleccionado: plan == 'Profesional',
          onTap: () => onSelected('Profesional'),
          features: const [
            'Usuarios ilimitados',
            'Parcelas ilimitadas',
            'Gestión de múltiples predios o ranchos',
            'Todo lo incluido en el Plan Productor',
            'Trazabilidad completa por lote de cosecha y venta',
            'Acceso total a la bitácora de auditoría y movimientos del equipo',
          ],
        ),
      ],
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.nombre,
    required this.precio,
    required this.color,
    required this.features,
    required this.pruebaGratis,
    required this.seleccionado,
    required this.onTap,
  });

  final String nombre;
  final String precio;
  final Color color;
  final List<String> features;
  final bool pruebaGratis;
  final bool seleccionado;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color:
                seleccionado ? color.withValues(alpha: .07) : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: seleccionado ? color : AppColors.border,
              width: seleccionado ? 2 : 1,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Plan $nombre',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
                    ),
                  ),
                  Icon(
                    seleccionado
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_off_rounded,
                    color: seleccionado ? color : AppColors.border,
                    size: 24,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    precio,
                    style: const TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink,
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Padding(
                    padding: EdgeInsets.only(bottom: 4),
                    child: Text(
                      'MXN / mes',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: AppColors.secondaryInk,
                      ),
                    ),
                  ),
                ],
              ),
              if (pruebaGratis) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.red,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text(
                    '30 días de prueba gratis',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 10),
              for (final feature in features)
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.check_rounded, size: 17, color: color),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          feature,
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.35,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AccessFormSection extends StatelessWidget {
  const _AccessFormSection(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.green,
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: .4,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(child: Divider()),
        ],
      ),
    );
  }
}

List<(String, String, AppGlyphType, String)> _destinationsForRole(
  UserRole role,
) => switch (role) {
  UserRole.admin => const [
    ('home', 'Tablero', AppGlyphType.dashboard, '/home'),
    ('cycles', 'Ciclos', AppGlyphType.sprout, '/cycles'),
    ('capture', 'Capturar', AppGlyphType.add, '/capture'),
    ('more', 'Más', AppGlyphType.more, '/more'),
  ],
  UserRole.capturista => const [
    ('capture', 'Capturar', AppGlyphType.add, '/capture'),
    ('cycles', 'Mis ciclos', AppGlyphType.sprout, '/cycles'),
    ('records', 'Bitácora', AppGlyphType.records, '/records'),
    ('more', 'Más', AppGlyphType.more, '/more'),
  ],
  UserRole.contador => const [
    ('home', 'Finanzas', AppGlyphType.chart, '/home'),
    ('sales', 'Ventas', AppGlyphType.sales, '/sales'),
    ('cycles', 'Ciclos', AppGlyphType.sprout, '/cycles'),
    ('more', 'Más', AppGlyphType.more, '/more'),
  ],
};

class TabShellScope extends InheritedWidget {
  const TabShellScope({required super.child, super.key});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabShellScope>() != null;

  @override
  bool updateShouldNotify(covariant TabShellScope oldWidget) => false;
}

class MainTabShell extends StatelessWidget {
  const MainTabShell({
    required this.currentPath,
    required this.child,
    super.key,
  });

  final String currentPath;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final destinations = _destinationsForRole(store.role);
    final selected = math.max(
      0,
      destinations.indexWhere((item) => item.$4 == currentPath),
    );
    return Scaffold(
      body: TabShellScope(child: child),
      bottomNavigationBar: SafeArea(
        top: false,
        child: ClipRRect(
          clipBehavior: Clip.antiAlias,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          child: ColoredBox(
            color: AppColors.navigationGreen,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: NavigationBar(
                animationDuration: const Duration(milliseconds: 420),
                selectedIndex: selected,
                destinations: [
                  for (final item in destinations)
                    NavigationDestination(
                      icon:
                          item.$1 == 'records'
                              ? Badge(
                                label: Text('${store.records.length}'),
                                child: AppGlyph(item.$3, size: 28),
                              )
                              : AppGlyph(item.$3, size: 28),
                      label: item.$2,
                    ),
                ],
                onDestinationSelected: (index) {
                  final target = destinations[index].$4;
                  if (target != currentPath) {
                    context.go(target);
                  }
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppShell extends StatelessWidget {
  const AppShell({
    required this.title,
    required this.current,
    required this.body,
    this.floatingActionButton,
    super.key,
  });

  final String title;
  final String current;
  final Widget body;
  final Widget? floatingActionButton;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final role = store.role;
    final hasPersistentNav = TabShellScope.of(context);
    final destinations = _destinationsForRole(role);
    final selected = math.max(
      0,
      destinations.indexWhere((item) => item.$1 == current),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (role != UserRole.capturista)
            IconButton(
              onPressed: () => context.push('/alerts'),
              icon:
                  store.alerts.isEmpty
                      ? const Icon(Icons.notifications_none_rounded, size: 28)
                      : Badge(
                        backgroundColor: AppColors.red,
                        label: Text('${store.alerts.length}'),
                        child: const Icon(
                          Icons.notifications_none_rounded,
                          size: 28,
                        ),
                      ),
            ),
          if (current == 'more')
            IconButton(
              tooltip: 'Cerrar sesión',
              onPressed: () => _confirmSignOut(context),
              icon: const Icon(
                Icons.logout_rounded,
                size: 30,
                color: AppColors.red,
              ),
            ),
          const SizedBox(width: 8),
        ],
      ),
      body: body,
      floatingActionButton: floatingActionButton,
      bottomNavigationBar:
          hasPersistentNav
              ? null
              : SafeArea(
                top: false,
                child: ClipRRect(
                  clipBehavior: Clip.antiAlias,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                  child: ColoredBox(
                    color: AppColors.navigationGreen,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: NavigationBar(
                        animationDuration: const Duration(
                          milliseconds: 420,
                        ),
                        selectedIndex: selected,
                        destinations: [
                          for (final item in destinations)
                            NavigationDestination(
                              icon:
                                  item.$1 == 'records'
                                      ? Badge(
                                        label: Text(
                                          '${context.watch<AppStore>().records.length}',
                                        ),
                                        child: AppGlyph(item.$3, size: 28),
                                      )
                                      : AppGlyph(item.$3, size: 28),
                              label: item.$2,
                            ),
                        ],
                        onDestinationSelected:
                            (index) => context.go(destinations[index].$4),
                      ),
                    ),
                  ),
                ),
              ),
    );
  }
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    if (store.role == UserRole.capturista) return const CaptureHomeScreen();
    final income = store.cycles.fold<double>(
      0,
      (sum, item) => sum + item.income,
    );
    final cost = store.cycles
        .where((item) => item.status != CycleStatus.planificado)
        .fold<double>(0, (sum, item) => sum + item.cost);
    final receivable = store.sales.fold<double>(
      0,
      (sum, sale) => sum + (sale.cancelled ? 0 : sale.total - sale.paid),
    );
    final harvestedKg = store.cycles.fold<double>(
      0,
      (sum, cycle) => sum + cycle.harvestedKg,
    );
    final lostKg = store.cycles.fold<double>(
      0,
      (sum, cycle) => sum + cycle.fieldLossKg + cycle.postHarvestLossKg,
    );
    final soldKg = store.sales
        .where((sale) => !sale.cancelled)
        .fold<double>(0, (sum, sale) => sum + sale.kg);
    final availableKg = store.cycles.fold<double>(
      0,
      (sum, cycle) => sum + store.availableKg(cycle),
    );
    final plantedArea = store.cycles.fold<double>(
      0,
      (sum, cycle) => sum + cycle.area,
    );
    final costPerKg = harvestedKg == 0 ? 0 : cost / harvestedKg;
    final yieldPerHa = plantedArea == 0 ? 0 : harvestedKg / plantedArea;
    final salesKg = soldKg;
    final averagePricePerKg =
        salesKg == 0
            ? 0
            : store.sales
                    .where((sale) => !sale.cancelled)
                    .fold<double>(0, (sum, sale) => sum + sale.total) /
                salesKg;
    final costCoverage = costPerKg == 0 ? 0 : averagePricePerKg / costPerKg;
    return AppShell(
      title:
          store.role == UserRole.contador
              ? 'Finanzas'
              : 'Buen día, ${store.currentUser.name.split(' ').first}',
      current: 'home',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          if (store.isLoadingData) const LinearProgressIndicator(),
          if (store.dataError != null) ...[
            InfoBanner(
              title: 'No se pudieron cargar los datos',
              text: store.dataError!,
              tone: AppColors.red,
              icon: Icons.cloud_off_rounded,
            ),
            const SizedBox(height: 12),
          ],
          const SizedBox(height: 8),
          HeroCard(
            eyebrow: 'Ganancia acumulada',
            value: money.format(income - cost),
            subtitle:
                '${(income == 0 ? 0 : (income - cost) / income * 100).toStringAsFixed(1)}% de margen',
            trailing: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: .13),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.trending_up_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
          ),
          if (store.role == UserRole.admin) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/catalog-form/client'),
                    icon: const Icon(Icons.person_add_alt_rounded),
                    label: const Text('Nuevo cliente'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => context.push('/form/cycle'),
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Nuevo ciclo'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          GridView.count(
            crossAxisCount: 2,
            childAspectRatio: .92,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              StatTile(
                label: 'Ingresos',
                value: money.format(income),
                icon: Icons.savings_rounded,
              ),
              StatTile(
                label: 'Costo total',
                value: money.format(cost),
                icon: Icons.payments_rounded,
                color: AppColors.earth,
              ),
              StatTile(
                label: 'Margen',
                value:
                    '${(income == 0 ? 0 : (income - cost) / income * 100).toStringAsFixed(1)}%',
                icon: Icons.percent_rounded,
              ),
              StatTile(
                label: 'Por cobrar',
                value: money.format(receivable),
                icon: Icons.schedule_rounded,
                color: AppColors.amber,
              ),
            ],
          ),
          const SizedBox(height: 20),
          MonthlySummary(income: income, cost: cost),
          if (harvestedKg > 0 && salesKg > 0) ...[
            const SizedBox(height: 24),
            const SectionTitle('Costo y precio por kilogramo'),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _Metric(
                            label: 'Costo por kg',
                            value: moneyExact.format(costPerKg),
                          ),
                        ),
                        Expanded(
                          child: _Metric(
                            label: 'Precio promedio',
                            value: moneyExact.format(averagePricePerKg),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    MiniBar(
                      label: 'Precio contra costo',
                      value:
                          costCoverage >= 1
                              ? 'Cubre el costo'
                              : 'No cubre el costo',
                      progress: costCoverage.clamp(0, 1).toDouble(),
                      color:
                          costCoverage >= 1 ? AppColors.green : AppColors.amber,
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (harvestedKg > 0 || lostKg > 0) ...[
            const SizedBox(height: 24),
            const SectionTitle('Producción'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.greenSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.strongGreenSurface),
              ),
              child: Wrap(
                runSpacing: 16,
                children: [
                  _CompactStat(
                    label: 'Cosechado',
                    value: '${quantity.format(harvestedKg)} kg',
                  ),
                  _CompactStat(
                    label: 'Merma',
                    value: '${quantity.format(lostKg)} kg',
                  ),
                  _CompactStat(
                    label: 'Vendido',
                    value: '${quantity.format(soldKg)} kg',
                  ),
                  _CompactStat(
                    label: 'Disponible',
                    value: '${quantity.format(availableKg)} kg',
                  ),
                  _CompactStat(
                    label: 'Costo por kg',
                    value: moneyExact.format(costPerKg),
                  ),
                  _CompactStat(
                    label: 'Rendimiento',
                    value: '${quantity.format(yieldPerHa)} kg/ha',
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 24),
          SectionTitle(
            'Alertas',
            action: TextButton(
              onPressed: () => context.push('/module/alertas'),
              child: const Text('Ver todas'),
            ),
          ),
          const SizedBox(height: 12),
          if (store.alerts.isEmpty)
            const EmptyState(
              title: 'Sin alertas',
              message: 'Las alertas aparecerán cuando haya datos que revisar.',
              actionLabel: 'Entendido',
              onAction: _noop,
            )
          else
            for (final alert in store.alerts) ...[
              InfoBanner(
                title: alert.title,
                text: alert.detail,
                tone:
                    alert.severity.toLowerCase() == 'alta'
                        ? AppColors.red
                        : alert.severity.toLowerCase() == 'media'
                        ? AppColors.amber
                        : AppColors.green,
                icon: Icons.notifications_active_outlined,
              ),
              const SizedBox(height: 10),
            ],
          const SizedBox(height: 24),
          SectionTitle(
            'Rentabilidad por ciclo',
            action: TextButton(
              onPressed: () => context.push('/module/comparativo'),
              child: const Text('Comparar'),
            ),
          ),
          const SizedBox(height: 12),
          if (store.cycles.isEmpty)
            EmptyState(
              title: 'Aún no hay ciclos',
              message:
                  'Registra tu predio y una parcela para poder crear el primer ciclo.',
              actionLabel: 'Configurar predios',
              onAction: () => context.push('/module/predios'),
            )
          else
            for (final cycle in store.cycles) ...[
              CycleCard(cycle: cycle),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: Theme.of(context).textTheme.labelMedium,
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: Theme.of(
            context,
          ).textTheme.headlineSmall?.copyWith(fontSize: 23),
        ),
      ],
    );
  }
}

class MonthlySummary extends StatefulWidget {
  const MonthlySummary({required this.income, required this.cost, super.key});

  final double income;
  final double cost;

  @override
  State<MonthlySummary> createState() => _MonthlySummaryState();
}

class _MonthlySummaryState extends State<MonthlySummary> {
  @override
  Widget build(BuildContext context) {
    final maxValue = math.max(widget.income, widget.cost);
    final margin =
        widget.income == 0
            ? 0
            : ((widget.income - widget.cost) / widget.income * 100);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'DATOS REGISTRADOS',
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Resumen financiero',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            MiniBar(
              label: 'Ingresos',
              value: money.format(widget.income),
              progress: maxValue == 0 ? 0 : widget.income / maxValue,
            ),
            const SizedBox(height: 16),
            MiniBar(
              label: 'Gastos',
              value: money.format(widget.cost),
              progress: maxValue == 0 ? 0 : widget.cost / maxValue,
              color: AppColors.earth,
            ),
            const SizedBox(height: 20),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Row(
              children: [
                _SummaryMetric(
                  label: 'INGRESOS',
                  value: money.format(widget.income),
                ),
                _SummaryMetric(
                  label: 'GASTOS',
                  value: money.format(widget.cost),
                ),
                _SummaryMetric(
                  label: 'MARGEN',
                  value: '${margin.toStringAsFixed(1)}%',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelSmall),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: Theme.of(context).textTheme.titleSmall),
          ),
        ],
      ),
    );
  }
}

class _DetailValueTile extends StatelessWidget {
  const _DetailValueTile({
    required this.label,
    required this.value,
    this.icon,
  });

  final IconData? icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final leadingIcon = icon;
    return ListTile(
      leading: leadingIcon == null ? null : IconBox(leadingIcon),
      title: Text(label, style: Theme.of(context).textTheme.bodySmall),
      subtitle: Text(
        value,
        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
          fontWeight: FontWeight.w600,
          color: AppColors.ink,
        ),
      ),
    );
  }
}

class _CompactStat extends StatelessWidget {
  const _CompactStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: (MediaQuery.sizeOf(context).width - 66) / 2,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: Theme.of(context).textTheme.labelMedium,
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
  }
}

class CaptureHomeScreen extends StatelessWidget {
  const CaptureHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final options = [
      ('Actividad', Icons.agriculture_rounded, 'activity'),
      ('Gasto', Icons.receipt_long_rounded, 'expense'),
      ('Cosecha', Icons.inventory_2_rounded, 'harvest'),
      ('Merma', Icons.compost_rounded, 'loss'),
      if (store.role == UserRole.admin)
        ('Nuevo ciclo', Icons.add_business_rounded, 'cycle'),
    ];
    return AppShell(
      title:
          store.role == UserRole.capturista
              ? 'Hola, ${store.currentUser.name.split(' ').first}'
              : 'Captura rápida',
      current: 'capture',
      body: RefreshIndicator(
        color: AppColors.green,
        onRefresh: store.loadWorkspace,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (store.isLoadingData) const LinearProgressIndicator(),
              if (store.dataError != null) ...[
                InfoBanner(
                  title: 'No se pudieron cargar los datos',
                  text: store.dataError!,
                  tone: AppColors.red,
                  icon: Icons.cloud_off_rounded,
                ),
                const SizedBox(height: 12),
              ],
              const InfoBanner(
                text:
                    'Registra lo que ocurrió hoy. Los datos se guardan en la bitácora del ciclo.',
                tone: AppColors.green,
                icon: Icons.touch_app_rounded,
              ),
              const SizedBox(height: 24),
              const SectionTitle('¿Qué quieres registrar?'),
              const SizedBox(height: 12),
              GridView.count(
                crossAxisCount: 2,
                childAspectRatio: 1.22,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                children: [
                  for (final option in options)
                    Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(18),
                        onTap: () => context.push('/form/${option.$3}'),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconBox(option.$2),
                              const Spacer(),
                              Text(
                                option.$1,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              const SizedBox(height: 2),
                              const Text('Nuevo registro'),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 24),
              const SectionTitle('Mis ciclos abiertos'),
              const SizedBox(height: 12),
              for (final cycle in store.cycles.where(
                (item) =>
                    item.status == CycleStatus.activo ||
                    item.status == CycleStatus.suspendido ||
                    item.status == CycleStatus.planificado,
              )) ...[
                CycleCard(cycle: cycle, hideMoney: true),
                const SizedBox(height: 12),
              ],
              const SizedBox(height: 12),
              const SectionTitle('Últimos registros'),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _RecordCount(
                    icon: Icons.inventory_2_rounded,
                    label: 'cosechas',
                    count:
                        store.records
                            .where((item) => item.kind == 'Cosecha')
                            .length,
                  ),
                  _RecordCount(
                    icon: Icons.receipt_long_rounded,
                    label: 'gastos',
                    count:
                        store.records
                            .where((item) => item.kind == 'Gasto')
                            .length,
                  ),
                  _RecordCount(
                    icon: Icons.agriculture_rounded,
                    label: 'actividades',
                    count:
                        store.records
                            .where((item) => item.kind == 'Actividad')
                            .length,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _RecordsChart(records: store.records),
              const SizedBox(height: 12),
              if (store.records.isEmpty)
                EmptyState(
                  title: 'Sin registros aún',
                  message: 'Toca + para crear tu primer registro',
                  actionLabel: 'Nuevo registro',
                  onAction: () => context.push('/form/activity'),
                )
              else ...[
                SizedBox(
                  height: 230,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: math.min(6, store.records.length),
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, index) {
                      final record = store.records[index];
                      return SizedBox(
                        width: 260,
                        child: _RecentRecordCard(
                          record: record,
                          hideMoney: store.role == UserRole.capturista,
                          canEdit: store.canEditRecord(record),
                          canDelete: store.canDeleteRecord(record),
                          onView:
                              () => showRecordDetailSheet(
                                context,
                                store,
                                record,
                                onEdit:
                                    () => _editRecentRecord(
                                      context,
                                      store,
                                      record,
                                    ),
                                onDelete:
                                    () => _deleteRecentRecord(
                                      context,
                                      store,
                                      record,
                                    ),
                              ),
                          onEdit:
                              () => _editRecentRecord(context, store, record),
                          onDelete:
                              () => _deleteRecentRecord(context, store, record),
                          onAttachments:
                              () => showRecordAttachmentsSheet(
                                context,
                                store,
                                record,
                              ),
                        ),
                      );
                    },
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => context.push('/records'),
                    child: const Text('Ver todos'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordsChart extends StatelessWidget {
  const _RecordsChart({required this.records});
  final List<ActivityRecord> records;

  @override
  Widget build(BuildContext context) {
    final values = [
      (
        'Cosecha',
        AppColors.green,
        records.where((item) => item.kind == 'Cosecha').length,
      ),
      (
        'Gasto',
        AppColors.earth,
        records.where((item) => item.kind == 'Gasto').length,
      ),
      (
        'Actividad',
        AppColors.blue,
        records.where((item) => item.kind == 'Actividad').length,
      ),
      (
        'Merma',
        AppColors.amber,
        records.where((item) => item.kind == 'Merma').length,
      ),
    ];
    final maxValue = values.fold<int>(1, (max, item) => math.max(max, item.$3));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.blue.withValues(alpha: .1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Center(
                    child: AppGlyph(AppGlyphType.chart, color: AppColors.blue),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Resumen de movimientos',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Distribución actual',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Text(
                  '${records.length}',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
            const SizedBox(height: 16),
            for (final item in values) ...[
              Row(
                children: [
                  SizedBox(
                    width: 76,
                    child: Text(
                      item.$1,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        minHeight: 8,
                        value: item.$3 / maxValue,
                        color: item.$2,
                        backgroundColor:
                            Theme.of(context).colorScheme.surfaceContainerHigh,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 18,
                    child: Text(
                      '${item.$3}',
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
              if (item != values.last) const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }
}

class _RecentRecordCard extends StatelessWidget {
  const _RecentRecordCard({
    required this.record,
    required this.hideMoney,
    required this.canEdit,
    required this.canDelete,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onAttachments,
  });

  final ActivityRecord record;
  final bool hideMoney;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onAttachments;

  @override
  Widget build(BuildContext context) {
    final color = _recordColor(record.kind);
    final displayValue =
        record.kind == 'Gasto' && hideMoney
            ? 'Importe restringido'
            : record.value == null
            ? null
            : record.unit == 'MXN'
            ? money.format(record.value)
            : '${quantity.format(record.value)} ${record.unit ?? 'kg'}';
    return Card(
      elevation: 1,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: canEdit ? onEdit : onView,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(
                    record.kind == 'Cobro'
                        ? 'Pagado'
                        : record.kind == 'Venta'
                        ? 'Pendiente'
                        : 'Borrador',
                    color,
                    icon: Icons.circle,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      DateFormat('dd MMM · HH:mm', 'es_MX').format(record.date),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.end,
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  IconBox(_recordIcon(record.kind), color: color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          record.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          record.detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      displayValue ?? record.kind,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: AppColors.green,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (record.attachmentEntityPath != null)
                    IconButton(
                      tooltip: 'Ver archivos adjuntos',
                      onPressed: onAttachments,
                      icon: const Icon(Icons.attach_file_rounded),
                    ),
                  if (canEdit) ...[
                    IconButton.filledTonal(
                      tooltip: 'Editar registro',
                      onPressed: onEdit,
                      icon: const AppGlyph(AppGlyphType.edit, size: 19),
                    ),
                  ],
                  if (canDelete)
                    IconButton(
                      tooltip: 'Eliminar registro',
                      color: AppColors.red,
                      onPressed: onDelete,
                      icon: const AppGlyph(
                        AppGlyphType.delete,
                        size: 19,
                        color: AppColors.red,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RecordCount extends StatelessWidget {
  const _RecordCount({
    required this.icon,
    required this.label,
    required this.count,
  });

  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Chip(
      avatar: Icon(icon, size: 16, color: AppColors.green),
      label: Text('$count $label'),
      side: const BorderSide(color: AppColors.border),
      backgroundColor: AppColors.section,
      visualDensity: VisualDensity.compact,
    );
  }
}

IconData _recordIcon(String kind) => switch (kind) {
  'Cosecha' => Icons.inventory_2_rounded,
  'Gasto' => Icons.receipt_long_rounded,
  'Venta' => Icons.local_shipping_rounded,
  'Cobro' => Icons.payments_rounded,
  _ => Icons.agriculture_rounded,
};

Color _recordColor(String kind) => switch (kind) {
  'Gasto' => AppColors.earth,
  'Merma' => AppColors.amber,
  'Venta' => AppColors.blue,
  'Cobro' => AppColors.green,
  'Ciclo' => AppColors.blue,
  _ => AppColors.green,
};

Future<void> _deleteRecentRecord(
  BuildContext context,
  AppStore store,
  ActivityRecord record,
) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          icon: const AppGlyph(AppGlyphType.delete, color: AppColors.red),
          title: const Text('¿Eliminar registro?'),
          content: Text(
            'Se quitará “${record.title}” y se actualizarán de inmediato la gráfica y los indicadores.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: FilledButton.styleFrom(backgroundColor: AppColors.red),
              child: const Text('Eliminar'),
            ),
          ],
        ),
  );
  if (confirmed != true || !context.mounted) return;
  if (store.isAuthenticated) {
    final path = record.resourcePath;
    final id = record.id;
    if (path == null || id == null) {
      mostrarAlertaError(context, 'No se pudo identificar el registro.');
      return;
    }
    try {
      await store.deleteResource('$path/$id');
      if (context.mounted) {
        mostrarExito(context, '${record.kind} eliminado correctamente.');
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        mostrarAlertaError(context, error.message);
      }
    }
    return;
  }
  final index = store.deleteRecord(record);
  if (index < 0) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: const Text('Registro eliminado. Vistas sincronizadas.'),
        action: SnackBarAction(
          label: 'Deshacer',
          onPressed: () => store.restoreRecord(record, index),
        ),
      ),
    );
}

Future<void> _editRecentRecord(
  BuildContext context,
  AppStore store,
  ActivityRecord record,
) async {
  if (store.isAuthenticated) {
    await showRecordEditSheet(context, store, record);
    return;
  }
  final title = TextEditingController(text: record.title);
  final detail = TextEditingController(text: record.detail);
  final value = TextEditingController(
    text: record.value == null ? '' : record.value!.toStringAsFixed(2),
  );
  var selectedKind = record.kind;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder:
        (sheetContext) => StatefulBuilder(
          builder:
              (sheetContext, setSheetState) => Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
                ),
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 32,
                            height: 4,
                            decoration: BoxDecoration(
                              color: Theme.of(context).colorScheme.outline,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        Text(
                          'Editar registro',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 24),
                        TextField(
                          controller: title,
                          decoration: const InputDecoration(
                            labelText: 'Concepto',
                            helperText:
                                'Identifica el movimiento en la bitácora.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: selectedKind,
                          decoration: const InputDecoration(
                            labelText: 'Categoría',
                            helperText:
                                'Clasificación usada por reportes y gráficos.',
                          ),
                          items:
                              [
                                    'Actividad',
                                    'Gasto',
                                    'Cosecha',
                                    'Merma',
                                    'Venta',
                                    'Cobro',
                                    'Ciclo',
                                  ]
                                  .map(
                                    (item) => DropdownMenuItem(
                                      value: item,
                                      child: Text(item),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setSheetState(() => selectedKind = value);
                            }
                          },
                        ),
                        if (selectedKind == 'Gasto' ||
                            selectedKind == 'Cosecha') ...[
                          const SizedBox(height: 12),
                          TextField(
                            controller: value,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText:
                                  selectedKind == 'Gasto'
                                      ? 'Monto del gasto'
                                      : 'Cantidad cosechada',
                              prefixText:
                                  selectedKind == 'Gasto' ? '\$ ' : null,
                              suffixText:
                                  selectedKind == 'Cosecha' ? ' kg' : null,
                              helperText:
                                  'Actualiza automáticamente los indicadores del ciclo.',
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextField(
                          readOnly: true,
                          decoration: InputDecoration(
                            labelText: 'Fecha',
                            hintText: DateFormat(
                              'dd/MM/yyyy',
                              'es_MX',
                            ).format(record.date),
                            suffixIcon: const Icon(
                              Icons.calendar_today_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: detail,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            labelText: 'Notas',
                            helperText: 'Información adicional del registro.',
                          ),
                        ),
                        const SizedBox(height: 12),
                        const InfoBanner(
                          title: 'Edición sincronizada',
                          text:
                              'El cambio se reflejará en la bitácora y las vistas relacionadas en memoria.',
                          tone: AppColors.blue,
                          icon: Icons.sync_rounded,
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              child: const Text('Cancelar'),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: () {
                                if (title.text.trim().isEmpty) return;
                                final hasMetric =
                                    selectedKind == 'Gasto' ||
                                    selectedKind == 'Cosecha';
                                final metric =
                                    hasMetric
                                        ? double.tryParse(value.text)
                                        : null;
                                if (hasMetric &&
                                    (metric == null || metric <= 0)) {
                                  return;
                                }
                                final syncedDetail =
                                    selectedKind == 'Gasto'
                                        ? detail.text.replaceFirst(
                                          RegExp(r'\$[0-9,.]+'),
                                          moneyExact.format(metric),
                                        )
                                        : selectedKind == 'Cosecha'
                                        ? detail.text.replaceFirst(
                                          RegExp(
                                            r'[0-9,.]+\s*(?:kg|ton|caja(?:\s+18\s+kg)?)',
                                            caseSensitive: false,
                                          ),
                                          '${quantity.format(metric)} kg',
                                        )
                                        : detail.text;
                                store.editRecord(
                                  record,
                                  title.text.trim(),
                                  syncedDetail.trim(),
                                  kind: selectedKind,
                                  value: metric,
                                );
                                Navigator.pop(sheetContext);
                              },
                              icon: const Icon(
                                Icons.check_circle_outline_rounded,
                              ),
                              label: const Text('Guardar'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
        ),
  );
  title.dispose();
  detail.dispose();
  value.dispose();
}

class CycleCard extends StatelessWidget {
  const CycleCard({required this.cycle, this.hideMoney = false, super.key});

  final FarmCycle cycle;
  final bool hideMoney;

  @override
  Widget build(BuildContext context) {
    final status = cycleStatusStyle(cycle.status);
    final progress =
        cycle.goalKg <= 0
            ? 0.0
            : (cycle.harvestedKg / cycle.goalKg).clamp(0.0, 1.0);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/cycles/${cycle.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const IconBox(Icons.grass_rounded),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      cycle.displayName.isNotEmpty
                          ? cycle.displayName
                          : 'Ciclo #${cycle.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.green,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(status.label, status.color, icon: status.icon),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                cycle.crop,
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 2),
              Text(
                '${cycle.parcel} · ${cycle.area} ha',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.secondaryInk,
                ),
              ),
              if (cycle.observations.trim().isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  cycle.observations.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              MiniBar(
                label: 'Meta de producción',
                value:
                    '${quantity.format(cycle.harvestedKg)} / ${quantity.format(cycle.goalKg)} kg',
                progress: progress,
              ),
              if (!hideMoney) ...[
                const Divider(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: _Metric(
                        label: cycle.profit >= 0 ? 'Ganancia' : 'Pérdida',
                        value: money.format(cycle.profit),
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class CyclesScreen extends StatefulWidget {
  const CyclesScreen({super.key});

  @override
  State<CyclesScreen> createState() => _CyclesScreenState();
}

class _CyclesScreenState extends State<CyclesScreen> {
  String filter = 'Todos';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final visible =
        filter == 'Todos'
            ? store.cycles
            : store.cycles.where((cycle) {
              return cycleStatusStyle(cycle.status).label ==
                  filter.replaceAll('s', '');
            }).toList();
    return AppShell(
      title: store.role == UserRole.capturista ? 'Mis ciclos' : 'Ciclos',
      current: 'cycles',
      floatingActionButton:
          store.role == UserRole.capturista
              ? null
              : FloatingActionButton.extended(
                onPressed: () => context.push('/form/cycle'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nuevo ciclo'),
              ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final label in [
                  'Todos',
                  'Activos',
                  'Suspendidos',
                  'Planificados',
                  'Finalizados',
                  'Cerrados',
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      child: FilterChip(
                        label: Text(label),
                        selected: filter == label,
                        onSelected: (_) => setState(() => filter = label),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (visible.isEmpty)
            EmptyState(
              title: 'No hay ciclos aquí',
              message:
                  'Prueba otro filtro o crea un ciclo para comenzar a registrar.',
              actionLabel: 'Quitar filtro',
              onAction: () => setState(() => filter = 'Todos'),
            )
          else
            for (final cycle in visible) ...[
              CycleCard(
                cycle: cycle,
                hideMoney: store.role == UserRole.capturista,
              ),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

Future<void> _executeCycleTransition(
  BuildContext context,
  AppStore store,
  FarmCycle cycle, {
  required String action,
  required String title,
  required String message,
  required String confirmLabel,
  required String successMessage,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(confirmLabel),
            ),
          ],
        ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await store.transitionCycle(cycle.id, action);
    if (!context.mounted) return;
    mostrarExito(context, successMessage);
  } on ApiException catch (error) {
    if (!context.mounted) return;
    mostrarAlertaError(context, error.message);
  }
}

Future<void> _editCycleSheet(
  BuildContext context,
  AppStore store,
  FarmCycle cycle,
) async {
  final formKey = GlobalKey<FormState>();
  final nameCtrl = TextEditingController(text: cycle.name);
  final goalCtrl = TextEditingController(
    text: cycle.goalKg > 0 ? cycle.goalKg.toStringAsFixed(0) : '',
  );
  final areaCtrl = TextEditingController(text: cycle.area.toStringAsFixed(2));
  final notesCtrl = TextEditingController(text: cycle.observations);
  final canEditArea = cycle.status == CycleStatus.planificado;
  var isSaving = false;

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (sheetContext) => StatefulBuilder(
          builder: (context, setModalState) {
            final bottomInset = math.max(
              MediaQuery.viewInsetsOf(sheetContext).bottom,
              MediaQuery.viewPaddingOf(sheetContext).bottom,
            );
            return SafeArea(
              top: false,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(20, 8, 20, bottomInset + 24),
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Editar datos del ciclo',
                        style: Theme.of(sheetContext).textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${cycle.crop} · ${cycle.parcel}',
                        style: Theme.of(
                          sheetContext,
                        ).textTheme.titleMedium?.copyWith(
                          color: AppColors.green,
                        ),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: nameCtrl,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Nombre o temporada del ciclo',
                          hintText: 'Ej. Otoño-Invierno 2026',
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (canEditArea) ...[
                        TextFormField(
                          controller: areaCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Superficie sembrada',
                            suffixText: 'ha',
                          ),
                          validator: (value) {
                            final parsed = parseDecimal(value ?? '');
                            if (parsed == null || parsed <= 0) {
                              return 'Ingresa una superficie mayor que cero.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                      ],
                      TextFormField(
                        controller: goalCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Meta de producción',
                          suffixText: 'kg',
                        ),
                        validator: (value) {
                          final parsed = parseDecimal(value ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'Ingresa una meta mayor que cero.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: notesCtrl,
                        maxLines: 3,
                        maxLength: 500,
                        decoration: const InputDecoration(
                          labelText: 'Descripción / observaciones del ciclo',
                          hintText:
                              'Describe qué se siembra, manejo, riego o notas relevantes',
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed:
                                  isSaving
                                      ? null
                                      : () => Navigator.pop(sheetContext),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed:
                                  isSaving
                                      ? null
                                      : () async {
                                        if (!formKey.currentState!.validate()) {
                                          return;
                                        }
                                        setModalState(() => isSaving = true);
                                        try {
                                          await store.updateResource(
                                            'ciclos/${cycle.id}',
                                            body: {
                                              'nombre': nameCtrl.text.trim(),
                                              'metaProduccionKg':
                                                  parseDecimal(goalCtrl.text) ??
                                                  cycle.goalKg,
                                              if (canEditArea)
                                                'superficieSembrada':
                                                    parseDecimal(
                                                      areaCtrl.text,
                                                    ) ??
                                                    cycle.area,
                                              'observaciones':
                                                  notesCtrl.text.trim(),
                                            },
                                          );
                                          if (!sheetContext.mounted) return;
                                          Navigator.pop(sheetContext);
                                          if (context.mounted) {
                                            mostrarExito(context, 'Datos guardados con éxito.');
                                          }
                                        } on ApiException catch (error) {
                                          if (sheetContext.mounted) {
                                              mostrarAlertaError(context, error.message);
                                          }
                                        } finally {
                                          if (sheetContext.mounted) {
                                            setModalState(
                                              () => isSaving = false,
                                            );
                                          }
                                        }
                                      },
                              icon:
                                  isSaving
                                      ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                      : const Icon(Icons.save_outlined),
                              label: Text(
                                isSaving ? 'Guardando…' : 'Guardar cambios',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
  );
  nameCtrl.dispose();
  goalCtrl.dispose();
  areaCtrl.dispose();
  notesCtrl.dispose();
}

class CycleDetailScreen extends StatelessWidget {
  const CycleDetailScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cycle = store.cycle(id);
    final canSeeMoney = store.role != UserRole.capturista;
    final isAdmin = store.role == UserRole.admin;
    final isClosed =
        cycle.status == CycleStatus.finalizado ||
        cycle.status == CycleStatus.cerrado ||
        cycle.status == CycleStatus.cancelado;
    return DefaultTabController(
      length: canSeeMoney ? 4 : 3,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                cycle.crop,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                cycle.displayName.isEmpty
                    ? cycle.parcel
                    : '${cycle.displayName} · ${cycle.parcel}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ),
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              const Tab(text: 'Resumen'),
              const Tab(text: 'Campo'),
              if (canSeeMoney) const Tab(text: 'Dinero'),
              const Tab(text: 'Historial'),
            ],
          ),
          actions: [
            if (isAdmin)
              PopupMenuButton<String>(
                tooltip: 'Acciones del ciclo',
                onSelected: (action) {
                  switch (action) {
                    case 'edit':
                      _editCycleSheet(context, store, cycle);
                      break;
                    case 'start':
                      _executeCycleTransition(
                        context,
                        store,
                        cycle,
                        action: 'iniciar',
                        title: 'Iniciar ciclo de producción',
                        message:
                            'El ciclo pasará a estado ACTIVO, la parcela quedará EN USO y podrás registrar cosechas, mermas y ventas.',
                        confirmLabel: 'Iniciar ciclo',
                        successMessage: 'Ciclo iniciado y activado.',
                      );
                      break;
                    case 'suspend':
                      _executeCycleTransition(
                        context,
                        store,
                        cycle,
                        action: 'suspender',
                        title: 'Suspender ciclo temporalmente',
                        message:
                            'El ciclo pasará a estado SUSPENDIDO. Podrás reanudarlo cuando las condiciones lo permitan.',
                        confirmLabel: 'Suspender',
                        successMessage: 'Ciclo suspendido.',
                      );
                      break;
                    case 'resume':
                      _executeCycleTransition(
                        context,
                        store,
                        cycle,
                        action: 'reanudar',
                        title: 'Reanudar ciclo de producción',
                        message:
                            'El ciclo volverá a estado ACTIVO en ${cycle.parcel}.',
                        confirmLabel: 'Reanudar ciclo',
                        successMessage: 'Ciclo reanudado correctamente.',
                      );
                      break;
                    case 'close':
                      context.push('/form/close?cycle=${cycle.id}');
                      break;
                    case 'cancel':
                      _executeCycleTransition(
                        context,
                        store,
                        cycle,
                        action: 'cancelar',
                        title: 'Cancelar ciclo',
                        message:
                            'El ciclo se marcará como CANCELADO, quedará excluido de comparativos y liberará la parcela.',
                        confirmLabel: 'Cancelar ciclo',
                        successMessage: 'Ciclo cancelado.',
                      );
                      break;
                    case 'reopen':
                      _executeCycleTransition(
                        context,
                        store,
                        cycle,
                        action: 'reabrir',
                        title: 'Reabrir ciclo cerrado',
                        message:
                            'El ciclo volverá a estado ACTIVO para permitir ajustes o registros adicionales.',
                        confirmLabel: 'Reabrir ciclo',
                        successMessage: 'Ciclo reabierto.',
                      );
                      break;
                  }
                },
                itemBuilder:
                    (_) => [
                      if (!isClosed)
                        const PopupMenuItem(
                          value: 'edit',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.edit_outlined),
                            title: Text('Editar datos del ciclo'),
                          ),
                        ),
                      if (cycle.status == CycleStatus.planificado)
                        const PopupMenuItem(
                          value: 'start',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.play_arrow_rounded,
                              color: AppColors.green,
                            ),
                            title: Text('Iniciar ciclo'),
                          ),
                        ),
                      if (cycle.status == CycleStatus.activo)
                        const PopupMenuItem(
                          value: 'suspend',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.pause_circle_outline_rounded,
                              color: AppColors.amber,
                            ),
                            title: Text('Suspender ciclo'),
                          ),
                        ),
                      if (cycle.status == CycleStatus.suspendido)
                        const PopupMenuItem(
                          value: 'resume',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.play_circle_outline_rounded,
                              color: AppColors.green,
                            ),
                            title: Text('Reanudar ciclo'),
                          ),
                        ),
                      if (cycle.status == CycleStatus.activo ||
                          cycle.status == CycleStatus.suspendido)
                        const PopupMenuItem(
                          value: 'close',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(Icons.lock_outline_rounded),
                            title: Text('Finalizar ciclo'),
                          ),
                        ),
                      if (!isClosed)
                        const PopupMenuItem(
                          value: 'cancel',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.cancel_outlined,
                              color: AppColors.red,
                            ),
                            title: Text(
                              'Cancelar ciclo',
                              style: TextStyle(color: AppColors.red),
                            ),
                          ),
                        ),
                      if (isClosed)
                        const PopupMenuItem(
                          value: 'reopen',
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              Icons.lock_open_rounded,
                              color: AppColors.green,
                            ),
                            title: Text('Reabrir ciclo'),
                          ),
                        ),
                    ],
              )
            else
              const SizedBox(width: 12),
          ],
        ),
        body: SafeArea(
          bottom: true,
          child: TabBarView(
            children: [
              _CycleSummary(cycle: cycle),
              _CycleField(cycle: cycle),
              if (canSeeMoney) _CycleMoney(cycle: cycle),
              _CycleHistory(cycle: cycle),
            ],
          ),
        ),
      ),
    );
  }
}

class _CycleSummary extends StatelessWidget {
  const _CycleSummary({required this.cycle});

  final FarmCycle cycle;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final isAdmin = store.role == UserRole.admin;
    final canSeeMoney = store.role != UserRole.capturista;
    final isClosed =
        cycle.status == CycleStatus.finalizado ||
        cycle.status == CycleStatus.cerrado ||
        cycle.status == CycleStatus.cancelado;
    final progress =
        cycle.goalKg <= 0
            ? 0.0
            : (cycle.harvestedKg / cycle.goalKg).clamp(0, 1).toDouble();
    final financialMax = math.max(cycle.income, cycle.cost);
    final availableForSaleKg = store.availableKg(cycle);
    final expenses =
        store.records
            .where(
              (record) => record.cycleId == cycle.id && record.kind == 'Gasto',
            )
            .toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (cycle.status == CycleStatus.planificado) ...[
          const InfoBanner(
            title: 'Ciclo planificado',
            text:
                'Este ciclo aún no se ha iniciado. Puedes registrar labores y gastos preparatorios, o iniciarlo para habilitar cosechas y ventas.',
            tone: AppColors.blue,
            icon: Icons.schedule_rounded,
          ),
          if (isAdmin) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed:
                  () => _executeCycleTransition(
                    context,
                    store,
                    cycle,
                    action: 'iniciar',
                    title: 'Iniciar ciclo de producción',
                    message:
                        'El ciclo pasará a estado ACTIVO y habilitará la captura de cosechas, mermas y ventas.',
                    confirmLabel: 'Iniciar ciclo',
                    successMessage: 'Ciclo iniciado y activado.',
                  ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Iniciar ciclo ahora'),
            ),
          ],
          const SizedBox(height: 16),
        ] else if (cycle.status == CycleStatus.suspendido) ...[
          const InfoBanner(
            title: 'Ciclo suspendido temporalmente',
            text:
                'El ciclo se encuentra pausado. Cuando estés listo para continuar la operación normal en la parcela, reanúdalo.',
            tone: AppColors.amber,
            icon: Icons.pause_circle_rounded,
          ),
          if (isAdmin) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed:
                  () => _executeCycleTransition(
                    context,
                    store,
                    cycle,
                    action: 'reanudar',
                    title: 'Reanudar ciclo de producción',
                    message:
                        'El ciclo volverá a estado ACTIVO en ${cycle.parcel}.',
                    confirmLabel: 'Reanudar ciclo',
                    successMessage: 'Ciclo reanudado correctamente.',
                  ),
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('Reanudar ciclo'),
            ),
          ],
          const SizedBox(height: 16),
        ],
        HeroCard(
          eyebrow: canSeeMoney ? 'Resultado del ciclo' : 'Avance de cosecha',
          value:
              canSeeMoney
                  ? money.format(cycle.profit)
                  : '${quantity.format(cycle.harvestedKg)} kg',
          subtitle:
              canSeeMoney
                  ? cycle.income == 0
                      ? 'Aún sin ingresos registrados'
                      : 'Margen ${(cycle.margin * 100).toStringAsFixed(2)}% · ROI ${(cycle.roi * 100).toStringAsFixed(2)}%'
                  : 'Meta ${quantity.format(cycle.goalKg)} kg · ${cycle.parcel}',
          trailing: SizedBox(
            width: 66,
            height: 66,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 7,
                  backgroundColor: Colors.white24,
                  color: AppColors.lime,
                ),
                Text(
                  '${(progress * 100).round()}%',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        SectionTitle(
          'Descripción del ciclo',
          action:
              isAdmin && !isClosed
                  ? TextButton.icon(
                    onPressed: () => _editCycleSheet(context, store, cycle),
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    label: const Text('Editar'),
                  )
                  : null,
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Builder(
                  builder: (context) {
                    final status = cycleStatusStyle(cycle.status);
                    return Row(
                      children: [
                        const IconBox(Icons.eco_rounded),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'CICLO DE PRODUCCIÓN',
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                              Text(
                                'Estado actual',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          status.label,
                          status.color,
                          icon: status.icon,
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                Text(
                  cycle.displayName.isNotEmpty ? cycle.displayName : cycle.crop,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                Text(
                  'Qué se siembra: ${cycle.crop} · ${cycle.parcel} (${cycle.area} ha)',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const Divider(height: 24),
                Text(
                  'PLAN Y OBSERVACIONES DEL AGRICULTOR',
                  style: Theme.of(context).textTheme.labelSmall,
                ),
                const SizedBox(height: 6),
                Text(
                  cycle.observations.trim().isNotEmpty
                      ? cycle.observations.trim()
                      : 'Sin descripción registrada. ${isAdmin && !isClosed ? 'Toca «Editar» para detallar qué se siembra o el plan de manejo de este ciclo.' : ''}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (cycle.startDate != null || cycle.endDate != null) ...[
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 16,
                    runSpacing: 6,
                    children: [
                      if (cycle.startDate != null)
                        Text(
                          'Inicio: ${shortDate.format(cycle.startDate!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (cycle.endDate != null)
                        Text(
                          isClosed
                              ? 'Cierre: ${shortDate.format(cycle.endDate!)}'
                              : 'Cierre estimado: ${shortDate.format(cycle.endDate!)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (cycle.cycleDurationDays != null)
                        Text(
                          'Duración típica: ${cycle.cycleDurationDays} días',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        const SectionTitle('Producción acumulada'),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                MiniBar(
                  label: 'Cosechado / meta',
                  value:
                      '${quantity.format(cycle.harvestedKg)} / ${quantity.format(cycle.goalKg)} kg',
                  progress: progress,
                ),
                const Divider(height: 28),
                Row(
                  children: [
                    Expanded(
                      child: _SummaryMetric(
                        label: 'COSECHADO',
                        value: '${quantity.format(cycle.harvestedKg)} kg',
                      ),
                    ),
                    Expanded(
                      child: _SummaryMetric(
                        label: 'MERMA POSCOSECHA',
                        value: '${quantity.format(cycle.postHarvestLossKg)} kg',
                      ),
                    ),
                    Expanded(
                      child: _SummaryMetric(
                        label: 'DISPONIBLE VENTA',
                        value: '${quantity.format(availableForSaleKg)} kg',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (canSeeMoney) ...[
          const SizedBox(height: 20),
          const SectionTitle('Ingreso contra costo'),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  MiniBar(
                    label: 'Ingreso',
                    value: money.format(cycle.income),
                    progress:
                        financialMax == 0 ? 0 : cycle.income / financialMax,
                  ),
                  const SizedBox(height: 16),
                  MiniBar(
                    label: 'Costo',
                    value: money.format(cycle.cost),
                    progress: financialMax == 0 ? 0 : cycle.cost / financialMax,
                    color: AppColors.earth,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionTitle('Gastos registrados'),
          const SizedBox(height: 12),
          if (expenses.isEmpty)
            const EmptyState(
              title: 'Sin gastos registrados',
              message: 'Los gastos de este ciclo aparecerán aquí.',
              actionLabel: 'Entendido',
              onAction: _noop,
            )
          else
            Card(
              child: Column(
                children: [
                  for (final expense in expenses)
                    ListTile(
                      leading: const IconBox(Icons.receipt_long_rounded),
                      title: Text(
                        resolveExpenseCategoryName(
                          store,
                          expense.sourceData['categoriaId'],
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (expense.detail.isNotEmpty) expense.detail,
                          shortDate.format(expense.date),
                        ].join(' · '),
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(money.format(expense.value ?? 0)),
                          const SizedBox(width: 4),
                          const Icon(Icons.chevron_right_rounded, size: 20),
                        ],
                      ),
                      onTap:
                          () => showRecordDetailSheet(
                            context,
                            store,
                            expense,
                            onEdit:
                                () => _editRecentRecord(context, store, expense),
                            onDelete:
                                () => _deleteRecentRecord(
                                  context,
                                  store,
                                  expense,
                                ),
                          ),
                    ),
                ],
              ),
            ),
        ],
        const SizedBox(height: 20),
        const SectionTitle('Ficha del ciclo'),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              _DetailValueTile(
                icon: Icons.grass_rounded,
                label: 'Cultivo y variedad',
                value: cycle.crop,
              ),
              if (cycle.displayName.isNotEmpty)
                _DetailValueTile(
                  icon: Icons.label_outline_rounded,
                  label: 'Temporada / nombre',
                  value: cycle.displayName,
                ),
              _DetailValueTile(
                icon: Icons.landscape_rounded,
                label: 'Parcela',
                value: cycle.parcel,
              ),
              _DetailValueTile(
                icon: Icons.square_foot_rounded,
                label: 'Superficie sembrada',
                value: '${cycle.area} ha',
              ),
              if (cycle.startDate != null)
                _DetailValueTile(
                  icon: Icons.calendar_today_rounded,
                  label: 'Fecha de inicio',
                  value: shortDate.format(cycle.startDate!),
                ),
              if (cycle.endDate != null)
                _DetailValueTile(
                  icon: Icons.event_available_rounded,
                  label:
                      isClosed ? 'Fecha de cierre' : 'Fecha límite / estimada',
                  value: shortDate.format(cycle.endDate!),
                ),
              _DetailValueTile(
                icon: Icons.scale_rounded,
                label: 'Cosechado bruto',
                value: '${quantity.format(cycle.harvestedKg)} kg',
              ),
              if (cycle.postHarvestLossKg > 0 || cycle.fieldLossKg > 0)
                _DetailValueTile(
                  icon: Icons.compost_rounded,
                  label: 'Merma (poscosecha / campo)',
                  value:
                      '${quantity.format(cycle.postHarvestLossKg)} / ${quantity.format(cycle.fieldLossKg)} kg',
                ),
              _DetailValueTile(
                icon: Icons.inventory_2_rounded,
                label: 'Disponible para venta',
                value: '${quantity.format(availableForSaleKg)} kg',
              ),
              if (canSeeMoney) ...[
                _DetailValueTile(
                  icon: Icons.local_shipping_rounded,
                  label: 'Vendido acumulado',
                  value: '${quantity.format(cycle.soldKg)} kg',
                ),
                _DetailValueTile(
                  icon: Icons.payments_rounded,
                  label: 'Costo por kg',
                  value: moneyExact.format(cycle.costPerKg),
                ),
                _DetailValueTile(
                  icon: Icons.sell_rounded,
                  label: 'Precio promedio',
                  value: moneyExact.format(cycle.pricePerKg),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class _CycleField extends StatelessWidget {
  const _CycleField({required this.cycle});

  final FarmCycle cycle;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final records =
        store.records
            .where(
              (record) => record.cycleId == cycle.id && record.kind != 'Gasto',
            )
            .toList();
    final locked =
        cycle.status == CycleStatus.finalizado ||
        cycle.status == CycleStatus.cerrado ||
        cycle.status == CycleStatus.cancelado;
    final isPlanned = cycle.status == CycleStatus.planificado;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (locked)
          const InfoBanner(
            title: 'Captura bloqueada',
            text:
                'Este ciclo está finalizado o cerrado. Los cobros pendientes siguen disponibles.',
            tone: AppColors.amber,
            icon: Icons.lock_rounded,
          )
        else ...[
          if (isPlanned) ...[
            const InfoBanner(
              title: 'Ciclo en estado Planificado',
              text:
                  'Puedes registrar actividades preparatorias (como preparación de suelo). Para registrar cosechas o mermas, primero inicia el ciclo en la pestaña Resumen.',
              tone: AppColors.blue,
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: 16),
          ],
          const SectionTitle('Registrar en campo'),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              ActionChip(
                avatar: const Icon(Icons.agriculture_rounded, size: 18),
                label: const Text('Registrar actividad'),
                onPressed:
                    () => context.push('/form/activity?cycle=${cycle.id}'),
              ),
              ActionChip(
                avatar: const Icon(Icons.inventory_2_rounded, size: 18),
                label: const Text('Registrar cosecha'),
                onPressed:
                    isPlanned
                        ? null
                        : () => context.push('/form/harvest?cycle=${cycle.id}'),
              ),
              ActionChip(
                avatar: const Icon(Icons.compost_rounded, size: 18),
                label: const Text('Registrar merma'),
                onPressed:
                    isPlanned
                        ? null
                        : () => context.push('/form/loss?cycle=${cycle.id}'),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        const SectionTitle('Movimientos de campo'),
        const SizedBox(height: 12),
        if (records.isEmpty)
          const EmptyState(
            title: 'Sin movimientos de campo',
            message: 'Las actividades, cosechas y mermas aparecerán aquí.',
            actionLabel: 'Entendido',
            onAction: _noop,
          )
        else
          Card(
            child: Column(
              children: [
                for (final record in records)
                  ListTile(
                    leading: IconBox(switch (record.kind) {
                      'Cosecha' => Icons.inventory_2_rounded,
                      'Merma' => Icons.compost_rounded,
                      _ => Icons.agriculture_rounded,
                    }),
                    title: Text(record.title),
                    subtitle: Text(
                      [
                        shortDate.format(record.date),
                        if (record.detail.isNotEmpty) record.detail,
                      ].join(' · '),
                    ),
                    trailing:
                        record.value == null
                            ? const Icon(Icons.chevron_right_rounded, size: 20)
                            : Text(
                              '${quantity.format(record.value)} ${record.unit ?? ''}'
                                  .trim(),
                            ),
                    onTap:
                        () => showRecordDetailSheet(
                          context,
                          store,
                          record,
                          onEdit:
                              () => _editRecentRecord(context, store, record),
                          onDelete:
                              () => _deleteRecentRecord(context, store, record),
                        ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _CycleMoney extends StatelessWidget {
  const _CycleMoney({required this.cycle});

  final FarmCycle cycle;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final role = store.role;
    final locked =
        cycle.status == CycleStatus.finalizado ||
        cycle.status == CycleStatus.cerrado ||
        cycle.status == CycleStatus.cancelado;
    final isPlanned = cycle.status == CycleStatus.planificado;
    final expenses =
        store.records
            .where(
              (record) => record.cycleId == cycle.id && record.kind == 'Gasto',
            )
            .toList();
    final sales =
        store.sales
            .where((sale) => sale.cycleId == cycle.id && !sale.cancelled)
            .toList();
    if (role == UserRole.capturista) {
      return const EmptyState(
        title: 'Acceso restringido',
        message:
            'Tu rol registra campo, pero no puede consultar costos, ventas ni cobros.',
        actionLabel: 'Entendido',
        onAction: _noop,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Row(
          children: [
            Expanded(
              child: StatTile(
                label: 'Costo',
                value: money.format(cycle.cost),
                icon: Icons.payments_rounded,
                color: AppColors.earth,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatTile(
                label: 'Ingreso',
                value: money.format(cycle.income),
                icon: Icons.savings_rounded,
              ),
            ),
          ],
        ),
        if (!locked) ...[
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed:
                      () => context.push('/form/expense?cycle=${cycle.id}'),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Registrar gasto'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  onPressed:
                      isPlanned
                          ? null
                          : () => context.push('/form/sale?cycle=${cycle.id}'),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Registrar venta'),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 20),
        const SectionTitle('Movimientos financieros'),
        const SizedBox(height: 12),
        if (expenses.isEmpty && sales.isEmpty)
          const EmptyState(
            title: 'Sin movimientos financieros',
            message: 'Los gastos y ventas aparecerán aquí.',
            actionLabel: 'Entendido',
            onAction: _noop,
          )
        else
          Card(
            child: Column(
              children: [
                for (final expense in expenses)
                  ListTile(
                    leading: const PlainLeadingIcon(
                      Icons.receipt_long_rounded,
                      color: AppColors.earth,
                    ),
                    title: Text(
                      resolveExpenseCategoryName(
                        store,
                        expense.sourceData['categoriaId'],
                      ),
                    ),
                    subtitle: Text(
                      [
                        if (expense.detail.isNotEmpty) expense.detail,
                        shortDate.format(expense.date),
                      ].join(' · '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(money.format(expense.value ?? 0)),
                        const SizedBox(width: 4),
                        const Icon(Icons.chevron_right_rounded, size: 20),
                      ],
                    ),
                    onTap:
                        () => showRecordDetailSheet(
                          context,
                          store,
                          expense,
                          onEdit:
                              () => _editRecentRecord(context, store, expense),
                          onDelete:
                              () =>
                                  _deleteRecentRecord(context, store, expense),
                        ),
                  ),
                for (final sale in sales)
                  ListTile(
                    leading: const PlainLeadingIcon(
                      Icons.local_shipping_rounded,
                    ),
                    title: Text(
                      sale.invoiceNumber.trim().isNotEmpty
                          ? sale.invoiceNumber.trim()
                          : 'Venta #${sale.id}',
                    ),
                    subtitle: Text(
                      '${sale.client} · ${quantity.format(sale.kg)} kg',
                    ),
                    trailing: Text(money.format(sale.total)),
                    onTap: () => context.push('/sales/${sale.id}'),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

void _noop() {}

class _CycleHistory extends StatelessWidget {
  const _CycleHistory({required this.cycle});

  final FarmCycle cycle;

  @override
  Widget build(BuildContext context) {
    final records =
        context
            .watch<AppStore>()
            .records
            .where((record) => record.cycleId == cycle.id)
            .toList();
    if (records.isEmpty) {
      return const EmptyState(
        title: 'Sin historial',
        message: 'Los registros de este ciclo aparecerán aquí.',
        actionLabel: 'Entendido',
        onAction: _noop,
      );
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      itemCount: records.length,
      itemBuilder: (context, index) {
        final record = records[index];
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                children: [
                  PlainLeadingIcon(
                    _recordIcon(record.kind),
                    color: _recordColor(record.kind),
                  ),
                  if (index < records.length - 1)
                    const Expanded(
                      child: VerticalDivider(width: 40, thickness: 2),
                    ),
                ],
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        record.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(record.detail),
                      const SizedBox(height: 4),
                      Text(
                        shortDate.format(record.date),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

String _humanizeQuality(String raw) => switch (raw.toUpperCase()) {
  'EXTRA' => 'Extra',
  'PRIMERA' => 'Primera',
  'SEGUNDA' => 'Segunda',
  'TERCERA' => 'Tercera',
  'INDUSTRIAL' || 'INDUSTRIA' => 'Industrial',
  _ => raw,
};

class SalesScreen extends StatefulWidget {
  const SalesScreen({super.key});

  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _SalesScreenState extends State<SalesScreen> {
  String filter = 'Vigentes';

  @override
  Widget build(BuildContext context) {
    final sales = context.watch<AppStore>().sales;
    final visible = switch (filter) {
      'Canceladas' => sales.where((item) => item.cancelled).toList(),
      'Todas' => sales,
      _ => sales.where((item) => !item.cancelled).toList(),
    };
    return AppShell(
      title: 'Ventas',
      current: 'sales',
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/form/sale'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva venta'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          const InfoBanner(
            text:
                'El estado de cobro se calcula automáticamente con los cobros y la fecha de vencimiento.',
            tone: AppColors.blue,
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final option in ['Vigentes', 'Canceladas', 'Todas'])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: filter == option,
                      label: Text(option),
                      onSelected: (_) => setState(() => filter = option),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (visible.isEmpty)
            EmptyState(
              title: 'Sin ventas en este filtro',
              message:
                  filter == 'Canceladas'
                      ? 'No hay ventas canceladas registradas.'
                      : 'Registra una venta o cambia el filtro para ver resultados.',
              actionLabel: 'Ver vigentes',
              onAction: () => setState(() => filter = 'Vigentes'),
            )
          else
            for (final sale in visible) ...[
              SaleCard(sale: sale),
              const SizedBox(height: 12),
            ],
        ],
      ),
    );
  }
}

class SaleCard extends StatelessWidget {
  const SaleCard({required this.sale, super.key});

  final Sale sale;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final style = paymentStatusStyle(sale.status);
    final cycleLabel = resolveCycleLabel(store, sale.cycleId);
    final invoiceLabel =
        sale.invoiceNumber.trim().isNotEmpty
            ? sale.invoiceNumber.trim()
            : 'Venta #${sale.id}';
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.push('/sales/${sale.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Row(
                children: [
                  const IconBox(Icons.local_shipping_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      '$invoiceLabel · ${quantity.format(sale.kg)} kg',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.darkGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (sale.cancelled)
                    const StatusPill(
                      'Cancelada',
                      AppColors.red,
                      icon: Icons.cancel_rounded,
                    )
                  else
                    StatusPill(style.label, style.color, icon: Icons.circle),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sale.client,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cycleLabel,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Divider(height: 28),
              Row(
                children: [
                  Expanded(
                    child: _Metric(
                      label: 'Total',
                      value: money.format(sale.total),
                    ),
                  ),
                  Expanded(
                    child: _Metric(
                      label: 'Saldo',
                      value: money.format(
                        sale.cancelled
                            ? 0
                            : (sale.total - sale.paid).clamp(
                              0,
                              double.infinity,
                            ),
                      ),
                    ),
                  ),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SaleDetailScreen extends StatelessWidget {
  const SaleDetailScreen({required this.id, super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final sale = store.sales.firstWhere((item) => item.id == id);
    final style = paymentStatusStyle(sale.status);
    final cycleLabel = resolveCycleLabel(store, sale.cycleId);
    final balance =
        sale.cancelled
            ? 0.0
            : (sale.total - sale.paid).clamp(0.0, double.infinity);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          sale.invoiceNumber.trim().isNotEmpty
              ? 'Venta · ${sale.invoiceNumber}'
              : 'Venta #${sale.id}',
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child:
                  sale.cancelled
                      ? const StatusPill(
                        'Cancelada',
                        AppColors.red,
                        icon: Icons.cancel_rounded,
                      )
                      : StatusPill(style.label, style.color),
            ),
          ),
        ],
      ),
      body: SafeArea(
        bottom: true,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
          children: [
            if (sale.cancelled) ...[
              const InfoBanner(
                title: 'Venta cancelada',
                text:
                    'Esta venta fue cancelada. Su volumen en kilogramos se reintegró al inventario disponible del ciclo.',
                tone: AppColors.red,
                icon: Icons.cancel_rounded,
              ),
              const SizedBox(height: 16),
            ],
            HeroCard(
              eyebrow: 'Total de la venta',
              value: money.format(sale.total),
              subtitle: '${quantity.format(sale.kg)} kg · ${sale.client}',
            ),
            const SizedBox(height: 20),
            const SectionTitle('Resumen de la operación'),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  _DetailValueTile(
                    icon: Icons.person_outline_rounded,
                    label: 'Cliente',
                    value: sale.client,
                  ),
                  _DetailValueTile(
                    icon: Icons.grass_rounded,
                    label: 'Ciclo y parcela',
                    value: cycleLabel,
                  ),
                  _DetailValueTile(
                    icon: Icons.receipt_outlined,
                    label: 'Factura / comprobante',
                    value:
                        sale.invoiceNumber.trim().isEmpty
                            ? 'Sin número registrado'
                            : sale.invoiceNumber,
                  ),
                  if (sale.date != null)
                    _DetailValueTile(
                      icon: Icons.calendar_today_rounded,
                      label: 'Fecha de venta',
                      value: shortDate.format(sale.date!),
                    ),
                  _DetailValueTile(
                    icon: Icons.event_rounded,
                    label: 'Fecha límite de pago',
                    value: shortDate.format(sale.dueDate),
                  ),
                  _DetailValueTile(
                    icon: Icons.scale_rounded,
                    label: 'Cantidad total vendida',
                    value: '${quantity.format(sale.kg)} kg',
                  ),
                  _DetailValueTile(
                    icon: Icons.sell_rounded,
                    label: 'Precio promedio por kg',
                    value: moneyExact.format(
                      sale.kg == 0 ? 0 : sale.total / sale.kg,
                    ),
                  ),
                  if (sale.discount > 0 || sale.tax > 0)
                    _DetailValueTile(
                      icon: Icons.calculate_outlined,
                      label: 'Subtotal antes de ajustes',
                      value: moneyExact.format(sale.subtotal),
                    ),
                  if (sale.discount > 0)
                    _DetailValueTile(
                      icon: Icons.discount_outlined,
                      label: 'Descuento aplicado',
                      value: '- ${moneyExact.format(sale.discount)}',
                    ),
                  if (sale.tax > 0)
                    _DetailValueTile(
                      icon: Icons.account_balance_outlined,
                      label: 'Impuesto trasladado',
                      value: '+ ${moneyExact.format(sale.tax)}',
                    ),
                  _DetailValueTile(
                    icon: Icons.payments_rounded,
                    label: 'Cobrado / Saldo pendiente',
                    value:
                        '${moneyExact.format(sale.paid)} / ${moneyExact.format(balance)}',
                  ),
                  if (sale.notes.trim().isNotEmpty)
                    _DetailValueTile(
                      icon: Icons.notes_rounded,
                      label: 'Notas / condiciones',
                      value: sale.notes.trim(),
                    ),
                ],
              ),
            ),
            if (sale.lines.isNotEmpty) ...[
              const SizedBox(height: 20),
              const SectionTitle('Desglose de producto vendido'),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < sale.lines.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final line = sale.lines[i];
                          return ListTile(
                            leading: const IconBox(Icons.inventory_2_rounded),
                            title: Text(
                              '${quantity.format(line.quantity)} ${line.unitLabel} · Calidad ${_humanizeQuality(line.quality)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              [
                                'Precio unitario: ${moneyExact.format(line.unitPrice)}',
                                'Equivalente: ${quantity.format(line.equivalentKg)} kg',
                                if (line.harvestId != null &&
                                    line.harvestId!.isNotEmpty)
                                  'Cosecha #${line.harvestId}',
                              ].join(' · '),
                            ),
                            trailing: Text(
                              moneyExact.format(line.subtotal),
                              style: Theme.of(
                                context,
                              ).textTheme.titleMedium?.copyWith(
                                color: AppColors.darkGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                      if (i < sale.lines.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            const SectionTitle('Archivos de la venta'),
            Card(
              child: ListTile(
                leading: const IconBox(Icons.attach_file_rounded),
                title: const Text('Comprobantes y documentos'),
                subtitle: const Text('Consultar, descargar o agregar archivos'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap:
                    () => showAttachmentsSheet(
                      context,
                      store,
                      path: 'ventas/${sale.id}/adjuntos',
                      title: 'Venta ${sale.id}',
                    ),
              ),
            ),
            const SizedBox(height: 20),
            const SectionTitle('Cobros'),
            const SizedBox(height: 12),
            _SalePaymentHistory(
              key: ValueKey('${sale.id}-${sale.paid}'),
              store: store,
              saleId: sale.id,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed:
                  sale.cancelled || sale.paid >= sale.total
                      ? null
                      : () => context.push('/form/payment?sale=${sale.id}'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Registrar cobro'),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed:
                  sale.cancelled
                      ? null
                      : () => showDialog<void>(
                        context: context,
                        builder:
                            (dialogContext) => AlertDialog(
                              title: const Text('Cancelar venta'),
                              content: const Text(
                                'La venta se conservará en la auditoría y los kg volverán a estar disponibles.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.pop(dialogContext),
                                  child: const Text('Volver'),
                                ),
                                FilledButton(
                                  onPressed: () async {
                                    Navigator.pop(dialogContext);
                                    try {
                                      await store.cancelSale(sale);
                                      if (!context.mounted) return;
                                      context.pop();
                                      if (store.dataError == null) {
                                        mostrarExito(context, 'Venta cancelada en el servidor.');
                                      } else {
                                        mostrarAlertaError(context, 'Los datos se guardaron, pero no se pudieron sincronizar con el servidor.');
                                      }
                                    } on ApiException catch (error) {
                                      if (!context.mounted) return;
                                      mostrarAlertaError(context, error.message);
                                    }
                                  },
                                  child: const Text('Cancelar venta'),
                                ),
                              ],
                            ),
                      ),
              icon: const Icon(Icons.block_rounded, color: AppColors.red),
              label: const Text(
                'Cancelar venta',
                style: TextStyle(color: AppColors.red),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalePaymentHistory extends StatefulWidget {
  const _SalePaymentHistory({
    required this.store,
    required this.saleId,
    super.key,
  });

  final AppStore store;
  final String saleId;

  @override
  State<_SalePaymentHistory> createState() => _SalePaymentHistoryState();
}

class _SalePaymentHistoryState extends State<_SalePaymentHistory> {
  late Future<List<Map<String, dynamic>>> _payments;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _payments = widget.store.listResource(
      'ventas/${widget.saleId}/cobros',
      queryParameters: const {'page': 1, 'limit': 100},
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Map<String, dynamic>>>(
    future: _payments,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        final message =
            error is ApiException
                ? error.message
                : 'No se pudieron cargar los cobros.';
        return InfoBanner(
          title: 'Historial no disponible',
          text: message,
          tone: AppColors.red,
          icon: Icons.cloud_off_rounded,
        );
      }
      final payments = snapshot.data ?? const [];
      if (payments.isEmpty) {
        return const InfoBanner(
          title: 'Sin cobros',
          text:
              'Registra un cobro para actualizar el saldo y el estado automáticamente.',
          tone: AppColors.amber,
        );
      }
      return Column(
        children: [
          for (final payment in payments)
            Card(
              child: ListTile(
                leading: const IconBox(Icons.payments_rounded),
                title: Text(money.format(_parseAmount(payment['monto']))),
                subtitle: Text(
                  [
                    _paymentDate(payment['fecha']),
                    _paymentMethod(payment['metodo']),
                    if (payment['referencia'] is String &&
                        (payment['referencia'] as String).isNotEmpty)
                      payment['referencia'] as String,
                  ].join(' · '),
                ),
                trailing: PopupMenuButton<String>(
                  tooltip: 'Acciones del cobro',
                  onSelected: (action) {
                    final id = payment['id']?.toString();
                    if (id == null || id.isEmpty) return;
                    switch (action) {
                      case 'attachments':
                        showAttachmentsSheet(
                          context,
                          widget.store,
                          path: 'cobros/$id/adjuntos',
                          title: 'Cobro $id',
                        );
                        break;
                      case 'annul':
                        _confirmAnnulPayment(id);
                        break;
                    }
                  },
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(
                          value: 'attachments',
                          child: Text('Archivos adjuntos'),
                        ),
                        PopupMenuItem(
                          value: 'annul',
                          child: Text('Anular cobro'),
                        ),
                      ],
                ),
              ),
            ),
        ],
      );
    },
  );

  double _parseAmount(Object? value) =>
      double.tryParse(value?.toString() ?? '') ?? 0;

  String _paymentDate(Object? value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? 'Fecha desconocida'
        : DateFormat('dd MMM yyyy', 'es_MX').format(date);
  }

  String _paymentMethod(Object? value) => switch (value) {
    'EFECTIVO' => 'Efectivo',
    'TRANSFERENCIA' => 'Transferencia',
    'CHEQUE' => 'Cheque',
    'TARJETA' => 'Tarjeta',
    'OTRO' => 'Otro',
    _ => 'Método no especificado',
  };

  Future<void> _confirmAnnulPayment(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('¿Anular cobro?'),
            content: const Text(
              'El cobro se conservará en la auditoría y el saldo de la venta se recalculará.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Volver'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Anular cobro'),
              ),
            ],
          ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await widget.store.annulPayment(id);
      if (!mounted) return;
      if (widget.store.dataError == null) {
        mostrarExito(context, 'Cobro anulado correctamente.');
      } else {
        mostrarAlertaError(context, 'Los datos se guardaron, pero no se pudieron sincronizar con el servidor.');
      }
    } on ApiException catch (error) {
      if (mounted) {
        mostrarAlertaError(context, error.message);
      }
    }
  }
}

class RecordsScreen extends StatelessWidget {
  const RecordsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final records = store.records;
    final hideMoney = store.role == UserRole.capturista;
    return AppShell(
      title: 'Mi bitácora',
      current: 'records',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          if (records.isEmpty)
            EmptyState(
              title: 'Sin registros en la bitácora',
              message: 'Tus movimientos capturados aparecerán aquí.',
              actionLabel: 'Capturar movimiento',
              onAction: () => context.push('/capture'),
            )
          else
            Card(
              child: Column(
                children: [
                  for (final record in records)
                    ListTile(
                      leading: IconBox(_recordIcon(record.kind)),
                      title: Text(
                        record.kind == 'Gasto'
                            ? resolveExpenseCategoryName(
                              store,
                              record.sourceData['categoriaId'],
                            )
                            : record.title,
                      ),
                      subtitle: Text(
                        record.kind == 'Gasto' && hideMoney
                            ? '${record.detail.isEmpty ? 'Gasto registrado' : record.detail.split('·').first} · Importe restringido'
                            : [
                              if (record.detail.isNotEmpty) record.detail,
                              resolveCycleLabel(store, record.cycleId),
                            ].join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            DateFormat('dd MMM', 'es_MX').format(record.date),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          PopupMenuButton<String>(
                            tooltip: 'Acciones del registro',
                            onSelected: (action) {
                              switch (action) {
                                case 'details':
                                  showRecordDetailSheet(
                                    context,
                                    store,
                                    record,
                                    onEdit:
                                        () => _editRecentRecord(
                                          context,
                                          store,
                                          record,
                                        ),
                                    onDelete:
                                        () => _deleteRecentRecord(
                                          context,
                                          store,
                                          record,
                                        ),
                                  );
                                  break;
                                case 'edit':
                                  _editRecentRecord(context, store, record);
                                  break;
                                case 'delete':
                                  _deleteRecentRecord(context, store, record);
                                  break;
                                case 'attachments':
                                  showRecordAttachmentsSheet(
                                    context,
                                    store,
                                    record,
                                  );
                                  break;
                              }
                            },
                            itemBuilder:
                                (_) => [
                                  const PopupMenuItem(
                                    value: 'details',
                                    child: Text('Ver detalles'),
                                  ),
                                  if (record.attachmentEntityPath != null)
                                    const PopupMenuItem(
                                      value: 'attachments',
                                      child: Text('Archivos adjuntos'),
                                    ),
                                  if (store.canEditRecord(record))
                                    const PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar'),
                                    ),
                                  if (store.canDeleteRecord(record))
                                    const PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Eliminar'),
                                    ),
                                ],
                          ),
                        ],
                      ),
                      onTap:
                          () => showRecordDetailSheet(
                            context,
                            store,
                            record,
                            onEdit:
                                () => _editRecentRecord(context, store, record),
                            onDelete:
                                () =>
                                    _deleteRecentRecord(context, store, record),
                          ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final role = store.role;
    final rawCompanyName = store.companyProfile?['nombre'];
    final companyName =
        rawCompanyName is String && rawCompanyName.trim().isNotEmpty
            ? rawCompanyName.trim()
            : 'Mi empresa';
    final rawPlan = store.companyProfile?['plan'];
    final rawPlanName = rawPlan is Map ? rawPlan['nombre'] : null;
    final planName =
        rawPlanName is String && rawPlanName.isNotEmpty ? rawPlanName : null;
    final rawSubscription = store.companyProfile?['estadoSuscripcion'];
    final subscription = rawSubscription is String ? rawSubscription : null;
    final roleLabel = switch (role) {
      UserRole.admin => 'Administrador',
      UserRole.capturista => 'Capturista',
      UserRole.contador => 'Contador',
    };
    final groups = <String, List<(String, IconData, String)>>{
      if (role != UserRole.capturista)
        'FINANZAS': [
          (
            'Cuentas por cobrar',
            Icons.receipt_long_outlined,
            'cuentas-por-cobrar',
          ),
          ('Gastos', Icons.payments_outlined, 'gastos'),
          ('Reportes', Icons.assessment_outlined, 'reportes'),
          ('Comparativo', Icons.compare_arrows_outlined, 'comparativo'),
        ],
      'OPERACIÓN': [
        ('Predios y parcelas', Icons.map_outlined, 'predios'),
        if (role != UserRole.capturista)
          ('Proveedores', Icons.local_shipping_outlined, 'proveedores'),
        if (role != UserRole.capturista)
          ('Clientes', Icons.people_outline, 'clientes'),
        ('Cultivos y variedades', Icons.grass_outlined, 'cultivos'),
        ('Categorías de gastos', Icons.category_outlined, 'categorias'),
        if (role != UserRole.capturista)
          ('Alertas', Icons.notifications_active_outlined, 'alertas'),
      ],
      if (role == UserRole.admin)
        'ADMINISTRACIÓN': [
          (
            'Usuarios y permisos',
            Icons.admin_panel_settings_outlined,
            'usuarios',
          ),
          ('Mi empresa', Icons.business_outlined, 'empresa'),
          ('Bitácora de auditoría', Icons.fact_check_outlined, 'auditoria'),
        ],
      'CUENTA': [
        ('Perfil', Icons.account_circle_outlined, 'perfil'),
        ('Ayuda', Icons.help_outline_rounded, 'ayuda'),
      ],
    };
    return AppShell(
      title: 'Más',
      current: 'more',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.green,
              borderRadius: BorderRadius.circular(22),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: .14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(Icons.eco_rounded, color: Colors.white),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        companyName,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            [
                              if (planName != null) planName,
                              roleLabel,
                            ].join(' · '),
                            style: const TextStyle(color: Colors.white70),
                          ),
                          if (subscription != null)
                            Builder(
                              builder: (context) {
                                final isOk =
                                    subscription == 'ACTIVA' ||
                                    subscription == 'PRUEBA';
                                final fg =
                                    isOk ? Colors.white : AppColors.red;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        isOk
                                            ? Colors.white.withValues(
                                              alpha: .18,
                                            )
                                            : Colors.white,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        isOk
                                            ? Icons.verified_rounded
                                            : Icons.warning_rounded,
                                        size: 13,
                                        color: fg,
                                      ),
                                      const SizedBox(width: 5),
                                      Text(
                                        subscription,
                                        style: TextStyle(
                                          color: fg,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          for (final group in groups.entries) ...[
            Text(group.key, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: [
                  for (final item in group.value)
                    ListTile(
                      leading: SizedBox(
                        width: 40,
                        child: Icon(
                          item.$2,
                          size: 28,
                          color:
                              Theme.of(
                                context,
                              ).colorScheme.onSecondaryContainer,
                        ),
                      ),
                      title: Text(item.$1),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => context.push('/module/${item.$3}'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }
}

class ModuleScreen extends StatelessWidget {
  const ModuleScreen({required this.slug, super.key});

  final String slug;

  static const titles = {
    'cuentas-por-cobrar': 'Cuentas por cobrar',
    'gastos': 'Gastos',
    'reportes': 'Reportes',
    'comparativo': 'Comparativo',
    'predios': 'Predios y parcelas',
    'proveedores': 'Proveedores',
    'clientes': 'Clientes',
    'cultivos': 'Cultivos y variedades',
    'categorias': 'Categorías de gastos',
    'alertas': 'Alertas',
    'usuarios': 'Usuarios y permisos',
    'empresa': 'Mi empresa',
    'auditoria': 'Bitácora de auditoría',
    'perfil': 'Perfil',
    'ayuda': 'Ayuda',
  };

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    if (!store.canAccess(slug)) {
      return Scaffold(
        appBar: AppBar(title: Text(titles[slug] ?? 'Módulo')),
        body: EmptyState(
          title: 'Acceso restringido',
          message: 'Tu rol no puede consultar este módulo ni sus datos.',
          actionLabel: 'Volver',
          onAction: () => context.pop(),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(titles[slug] ?? 'Módulo')),
      floatingActionButton:
          slug == 'cultivos' && store.role == UserRole.admin
              ? FloatingActionButton.extended(
                onPressed: () => showCreateCropSheet(context, store),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Nuevo cultivo'),
              )
              : null,
      body: SafeArea(bottom: true, child: _moduleBody(context)),
    );
  }

  Widget _moduleBody(BuildContext context) {
    return switch (slug) {
      'cuentas-por-cobrar' => const _ReceivablesModule(),
      'gastos' => const _ExpensesModule(),
      'predios' => const _PropertiesModule(),
      'clientes' => const _ClientsModule(),
      'usuarios' => const _UsersModule(),
      'auditoria' => const _AuditModule(),
      'alertas' => const _AlertsModule(),
      'comparativo' => const _ComparisonModule(),
      'cultivos' => const _CropsModule(),
      'categorias' => const _CategoriesModule(),
      'proveedores' => const _SuppliersModule(),
      'reportes' => const _ReportsModule(),
      'empresa' => const _CompanyModule(),
      'perfil' => const _ProfileModule(),
      'ayuda' => const _HelpModule(),
      _ => EmptyState(
        title: 'Módulo sin datos',
        message: 'Agrega el primer registro para comenzar.',
        actionLabel: 'Agregar',
        onAction: () {
          context.push('/capture');
        },
      ),
    };
  }
}

class _ReceivablesModule extends StatefulWidget {
  const _ReceivablesModule();

  @override
  State<_ReceivablesModule> createState() => _ReceivablesModuleState();
}

class _ReceivablesModuleState extends State<_ReceivablesModule> {
  PaymentStatus? filter;

  @override
  Widget build(BuildContext context) {
    final sales = context.watch<AppStore>().sales.where(
      (sale) =>
          !sale.cancelled &&
          sale.paid < sale.total &&
          (filter == null || sale.status == filter),
    );
    final total = sales.fold<double>(
      0,
      (sum, sale) => sum + sale.total - sale.paid,
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        HeroCard(
          eyebrow: 'Saldo por cobrar',
          value: money.format(total),
          subtitle: '${sales.length} ventas con saldo',
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final option in <(String, PaymentStatus?)>[
                ('Todas', null),
                ('Pendiente', PaymentStatus.pendiente),
                ('Parcial', PaymentStatus.parcial),
                ('Vencida', PaymentStatus.vencida),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: filter == option.$2,
                    label: Text(option.$1),
                    onSelected: (_) => setState(() => filter = option.$2),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (sales.isEmpty)
          EmptyState(
            title: 'Sin cuentas en este filtro',
            message: 'Prueba otro estado de cobro para ver resultados.',
            actionLabel: 'Ver todas',
            onAction: () => setState(() => filter = null),
          ),
        for (final sale in sales) ...[
          SaleCard(sale: sale),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => context.push('/form/payment?sale=${sale.id}'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Registrar cobro'),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _ExpensesModule extends StatelessWidget {
  const _ExpensesModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final expenses =
        store.records.where((record) => record.kind == 'Gasto').toList();
    final total = expenses.fold<double>(
      0,
      (sum, record) => sum + (record.value ?? 0),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        InfoBanner(
          title: 'Toca un gasto para ver su detalle',
          text:
              '${expenses.length} gastos registrados · ${money.format(total)} acumulados. Selecciona cualquier gasto para ver su desglose, archivos adjuntos, editarlo o eliminarlo.',
          tone: AppColors.earth,
          icon: Icons.receipt_long_rounded,
        ),
        if (store.role != UserRole.contador) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => context.push('/form/expense'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Registrar gasto'),
          ),
        ],
        const SizedBox(height: 16),
        if (expenses.isEmpty)
          EmptyState(
            title: 'Sin gastos registrados',
            message: 'Los gastos capturados aparecerán aquí.',
            actionLabel:
                store.role == UserRole.contador
                    ? 'Entendido'
                    : 'Registrar gasto',
            onAction: () => context.push('/form/expense'),
          )
        else
          Card(
            child: Column(
              children: [
                for (var i = 0; i < expenses.length; i++) ...[
                  Builder(
                    builder: (context) {
                      final record = expenses[i];
                      final source = record.sourceData;
                      final categoryName = resolveExpenseCategoryName(
                        store,
                        source['categoriaId'],
                      );
                      final cycleLabel = resolveCycleLabel(
                        store,
                        record.cycleId,
                      );
                      final receipt =
                          source['numeroComprobante']?.toString().trim() ?? '';
                      final subtitleParts = <String>[
                        if (record.detail.trim().isNotEmpty)
                          record.detail.trim(),
                        cycleLabel,
                        shortDate.format(record.date),
                        if (receipt.isNotEmpty) 'Comp. $receipt',
                      ];
                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: const IconBox(
                          Icons.receipt_long_rounded,
                          color: AppColors.earth,
                        ),
                        title: Text(
                          categoryName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          subtitleParts.join(' · '),
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                        ),
                        onTap:
                            () => showRecordDetailSheet(
                              context,
                              store,
                              record,
                              onEdit:
                                  () =>
                                      _editRecentRecord(context, store, record),
                              onDelete:
                                  () => _deleteRecentRecord(
                                    context,
                                    store,
                                    record,
                                  ),
                            ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              money.format(record.value ?? 0),
                              style: Theme.of(
                                context,
                              ).textTheme.titleMedium?.copyWith(
                                color: AppColors.darkGreen,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Acciones del gasto',
                              onSelected: (action) {
                                switch (action) {
                                  case 'details':
                                    showRecordDetailSheet(
                                      context,
                                      store,
                                      record,
                                      onEdit:
                                          () => _editRecentRecord(
                                            context,
                                            store,
                                            record,
                                          ),
                                      onDelete:
                                          () => _deleteRecentRecord(
                                            context,
                                            store,
                                            record,
                                          ),
                                    );
                                    break;
                                  case 'attachments':
                                    showRecordAttachmentsSheet(
                                      context,
                                      store,
                                      record,
                                    );
                                    break;
                                  case 'edit':
                                    _editRecentRecord(context, store, record);
                                    break;
                                  case 'delete':
                                    _deleteRecentRecord(context, store, record);
                                    break;
                                }
                              },
                              itemBuilder:
                                  (_) => [
                                    const PopupMenuItem(
                                      value: 'details',
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          Icons.info_outline_rounded,
                                        ),
                                        title: Text('Ver detalles'),
                                      ),
                                    ),
                                    if (record.attachmentEntityPath != null)
                                      const PopupMenuItem(
                                        value: 'attachments',
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            Icons.attach_file_rounded,
                                          ),
                                          title: Text('Archivos adjuntos'),
                                        ),
                                      ),
                                    if (store.canEditRecord(record))
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(Icons.edit_outlined),
                                          title: Text('Editar gasto'),
                                        ),
                                      ),
                                    if (store.canDeleteRecord(record))
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: ListTile(
                                          contentPadding: EdgeInsets.zero,
                                          leading: Icon(
                                            Icons.delete_outline_rounded,
                                            color: AppColors.red,
                                          ),
                                          title: Text(
                                            'Eliminar gasto',
                                            style: TextStyle(
                                              color: AppColors.red,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                  if (i < expenses.length - 1) const Divider(height: 1),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _PropertiesModule extends StatelessWidget {
  const _PropertiesModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final canEdit = store.role == UserRole.admin;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        InfoBanner(
          title:
              canEdit ? 'Administración habilitada' : 'Vista de solo lectura',
          text:
              canEdit
                  ? 'Crea predios y parcelas sin superar la superficie disponible.'
                  : 'Tu rol puede consultar la estructura, pero no modificarla.',
          tone: AppColors.green,
          icon: Icons.map_rounded,
        ),
        const SizedBox(height: 16),
        if (store.properties.isEmpty)
          EmptyState(
            title: 'Aún no hay predios',
            message: 'Crea el primer predio para organizar sus parcelas.',
            actionLabel: canEdit ? 'Crear predio' : 'Entendido',
            onAction:
                canEdit
                    ? () => context.push('/catalog-form/property')
                    : () => context.pop(),
          ),
        for (final property in store.properties) ...[
          SectionTitle(
            property.name,
            action:
                canEdit
                    ? PopupMenuButton<String>(
                      tooltip: 'Acciones del predio',
                      onSelected: (value) {
                        if (value == 'edit') {
                          context.push(
                            '/catalog-form/property?id=${property.id}',
                          );
                        } else if (value == 'delete') {
                          _deleteResource(
                            context,
                            store,
                            path: 'predios/${property.id}',
                            label: 'predio',
                          );
                        }
                      },
                      itemBuilder:
                          (_) => const [
                            PopupMenuItem(
                              value: 'edit',
                              child: Text('Editar predio'),
                            ),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Dar de baja'),
                            ),
                          ],
                    )
                    : null,
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  MiniBar(
                    label: 'Superficie ocupada',
                    value:
                        '${property.occupiedArea.toStringAsFixed(1)} / ${property.area.toStringAsFixed(1)} ha',
                    progress: property.occupiedArea / property.area,
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '${property.location} · ${property.availableArea.toStringAsFixed(1)} ha disponibles',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final (index, parcel) in property.parcels.indexed) ...[
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const IconBox(Icons.landscape_rounded),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      parcel.name,
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${parcel.area.toStringAsFixed(1)} ha · ${parcel.soil}',
                                      style:
                                          Theme.of(
                                            context,
                                          ).textTheme.bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              if (canEdit)
                                PopupMenuButton<String>(
                                  tooltip: 'Acciones de la parcela',
                                  onSelected: (value) {
                                    if (value == 'edit') {
                                      context.push(
                                        '/catalog-form/parcel?id=${parcel.id}',
                                      );
                                    } else if (value == 'delete') {
                                      _deleteResource(
                                        context,
                                        store,
                                        path: 'parcelas/${parcel.id}',
                                        label: 'parcela',
                                      );
                                    }
                                  },
                                  itemBuilder:
                                      (_) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: Text('Editar parcela'),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: Text('Dar de baja'),
                                        ),
                                      ],
                                ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.only(left: 56, top: 8),
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                StatusPill(
                                  switch (parcel.status) {
                                    'EN_USO' => 'En uso',
                                    'DESCANSO' => 'En descanso',
                                    'INACTIVA' => 'Inactiva',
                                    _ => 'Disponible',
                                  },
                                  switch (parcel.status) {
                                    'EN_USO' => AppColors.blue,
                                    'DESCANSO' => AppColors.amber,
                                    'INACTIVA' => AppColors.tertiaryInk,
                                    _ => AppColors.green,
                                  },
                                ),
                                if (parcel.coordinates.trim().isNotEmpty &&
                                    parcel.coordinates.trim() != ',')
                                  Text(
                                    'Coord. ${parcel.coordinates.trim()}',
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (index < property.parcels.length - 1)
                      const Divider(height: 16),
                  ],
                ],
              ),
            ),
          ),
          if (canEdit) ...[
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => context.push('/catalog-form/parcel'),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Agregar parcela'),
            ),
          ],
          const SizedBox(height: 20),
        ],
        if (canEdit && store.properties.isNotEmpty) ...[
          OutlinedButton.icon(
            onPressed: () => context.push('/catalog-form/property'),
            icon: const Icon(Icons.add_business_rounded),
            label: const Text('Agregar otro predio'),
          ),
        ],
      ],
    );
  }
}

String _humanizeClientChannel(String raw) => switch (raw.toUpperCase()) {
  'MERCADO_MAYOREO' => 'Mercado de mayoreo',
  'DISTRIBUIDOR' => 'Distribuidor',
  'SUPERMERCADO' => 'Supermercado',
  'RESTAURANTE' => 'Restaurante',
  'EXPORTADOR' => 'Exportador',
  'MENUDEO' => 'Menudeo',
  'OTRO' => 'Otro canal',
  _ => raw,
};

class _ClientsModule extends StatelessWidget {
  const _ClientsModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final channels = <String, int>{};
    for (final client in store.clients.where((item) => item.active)) {
      final label = _humanizeClientChannel(client.kind);
      channels.update(label, (count) => count + 1, ifAbsent: () => 1);
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Card(
          child: Column(
            children: [
              const ListTile(
                title: Text('Clientes activos por canal'),
                leading: IconBox(Icons.storefront_rounded),
              ),
              if (channels.isEmpty)
                const ListTile(title: Text('Aún no hay canales registrados.'))
              else
                for (final entry in channels.entries)
                  ListTile(
                    title: Text(entry.key),
                    trailing: Text('${entry.value}'),
                  ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (store.clients.isEmpty)
          EmptyState(
            title: 'Aún no hay clientes',
            message: 'Agrega un comprador para registrar ventas y canales.',
            actionLabel: 'Agregar cliente',
            onAction: () => context.push('/catalog-form/client'),
          )
        else
          Card(
            child: Column(
              children: [
                for (final client in store.clients)
                  ListTile(
                    leading: IconBox(
                      Icons.handshake_rounded,
                      color:
                          client.active
                              ? AppColors.green
                              : AppColors.tertiaryInk,
                    ),
                    title: Text(client.name),
                    subtitle: Text(
                      '${client.rfc.isEmpty ? 'Sin RFC' : client.rfc} · ${_humanizeClientChannel(client.kind)}\n'
                      '${client.phone.isEmpty ? 'Sin teléfono' : client.phone} · '
                      '${client.email.isEmpty ? 'Sin correo' : client.email}',
                    ),
                    trailing:
                        store.isAuthenticated
                            ? PopupMenuButton<String>(
                              tooltip: 'Acciones del cliente',
                              onSelected: (value) {
                                if (value == 'edit') {
                                  context.push(
                                    '/catalog-form/client?id=${client.id}',
                                  );
                                } else if (value == 'delete') {
                                  _deleteResource(
                                    context,
                                    store,
                                    path: 'clientes/${client.id}',
                                    label: 'cliente',
                                  );
                                }
                              },
                              itemBuilder:
                                  (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Dar de baja'),
                                    ),
                                  ],
                            )
                            : PopupMenuButton<String>(
                              tooltip: 'Acciones del cliente',
                              onSelected: (value) {
                                if (value == 'toggle') {
                                  store.togglePartner(client);
                                }
                              },
                              itemBuilder:
                                  (_) => [
                                    PopupMenuItem(
                                      value: 'toggle',
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          client.active
                                              ? Icons.person_off_rounded
                                              : Icons.person_add_alt_1_rounded,
                                        ),
                                        title: Text(
                                          client.active
                                              ? 'Desactivar'
                                              : 'Reactivar',
                                        ),
                                      ),
                                    ),
                                  ],
                            ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => context.push('/catalog-form/client'),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar cliente'),
        ),
      ],
    );
  }
}

class _UsersModule extends StatelessWidget {
  const _UsersModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final usage = store.companyProfile?['cuotas'];
    final maxUsers =
        usage is Map
            ? int.tryParse('${usage['maxUsuarios']}') ?? 0
            : store.isAuthenticated
            ? 0
            : 5;
    final activeUsers =
        usage is Map
            ? int.tryParse('${usage['usuariosActivos']}') ?? store.users.length
            : store.users.length;
    final hasQuota = maxUsers > 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        InfoBanner(
          title:
              hasQuota
                  ? '$activeUsers de $maxUsers usuarios'
                  : 'Cuota de usuarios no disponible',
          text:
              hasQuota
                  ? 'Tu plan permite agregar ${math.max(0, maxUsers - activeUsers)} personas más.'
                  : 'No se pudo consultar el límite vigente del plan.',
          tone: AppColors.green,
          icon: Icons.group_add_rounded,
        ),
        const SizedBox(height: 12),
        MiniBar(
          label: 'Uso del plan',
          value: hasQuota ? '${(activeUsers / maxUsers * 100).round()}%' : '—',
          progress: hasQuota ? activeUsers / maxUsers : 0,
        ),
        const SizedBox(height: 20),
        if (store.users.isEmpty)
          EmptyState(
            title: 'Aún no hay usuarios',
            message: 'Agrega una persona y asígnale su rol en el sistema.',
            actionLabel: 'Agregar usuario',
            onAction: () => context.push('/catalog-form/user'),
          ),
        for (final user in store.users) ...[
          _UserCard(
            user: user,
            permissions: switch (user.role) {
              UserRole.admin => '19 permisos · Control total',
              UserRole.capturista => 'Actividad · Gasto · Cosecha · Merma',
              UserRole.contador => 'Finanzas · Ventas · Cobros · Reportes',
            },
          ),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          onPressed:
              !hasQuota || activeUsers >= maxUsers
                  ? null
                  : () => context.push('/catalog-form/user'),
          icon: const Icon(Icons.person_add_rounded),
          label: const Text('Agregar usuario'),
        ),
        const SizedBox(height: 24),
        const SectionTitle('Catálogo de 19 permisos'),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final permission in AppStore.permissions)
              StatusPill(
                permission,
                AppColors.green,
                icon: Icons.check_rounded,
              ),
          ],
        ),
      ],
    );
  }
}

Future<void> _toggleUser(
  BuildContext context,
  AppStore store,
  AppUser user,
) async {
  try {
    await store.toggleUser(user);
    if (!context.mounted) return;
    mostrarExito(context, store.isAuthenticated ? 'Datos guardados con éxito.' : 'Estado del usuario actualizado.');
  } on ApiException catch (error) {
    if (context.mounted) {
      mostrarAlertaError(context, error.message);
    }
  }
}

class _UserCard extends StatelessWidget {
  const _UserCard({required this.user, required this.permissions});

  final AppUser user;
  final String permissions;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: IconBox(
          Icons.badge_rounded,
          color: user.active ? AppColors.green : AppColors.tertiaryInk,
        ),
        title: Text(user.name),
        subtitle: Text(
          [
            [
              if (user.email.trim().isNotEmpty) user.email.trim(),
              if (user.phone.trim().isNotEmpty) user.phone.trim(),
            ].join(' · '),
            permissions,
          ].where((line) => line.isNotEmpty).join('\n'),
        ),
        trailing: PopupMenuButton<String>(
          tooltip: 'Acciones del usuario',
          onSelected: (value) {
            if (value == 'toggle') {
              _toggleUser(context, context.read<AppStore>(), user);
            } else if (value == 'edit' && user.id != null) {
              context.push('/catalog-form/user?id=${user.id}');
            } else if (value == 'delete' && user.id != null) {
              _deleteResource(
                context,
                context.read<AppStore>(),
                path: 'usuarios/${user.id}',
                label: 'usuario',
              );
            }
          },
          itemBuilder:
              (_) => [
                PopupMenuItem(
                  enabled:
                      user.id != null &&
                      user != context.read<AppStore>().currentUser,
                  value: 'edit',
                  child: const ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.edit_rounded),
                    title: Text('Editar'),
                  ),
                ),
                PopupMenuItem(
                  enabled: user != context.read<AppStore>().currentUser,
                  value: 'toggle',
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      user.active
                          ? Icons.block_rounded
                          : Icons.check_circle_rounded,
                    ),
                    title: Text(user.active ? 'Desactivar' : 'Reactivar'),
                  ),
                ),
                if (user.id != null &&
                    user != context.read<AppStore>().currentUser)
                  const PopupMenuItem(
                    value: 'delete',
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        Icons.person_remove_outlined,
                        color: AppColors.red,
                      ),
                      title: Text(
                        'Dar de baja',
                        style: TextStyle(color: AppColors.red),
                      ),
                    ),
                  ),
              ],
          child: StatusPill(
            user.active ? user.role.name.toUpperCase() : 'INACTIVO',
            user.active ? AppColors.green : AppColors.tertiaryInk,
            icon:
                user.active
                    ? Icons.verified_user_rounded
                    : Icons.person_off_rounded,
          ),
        ),
      ),
    );
  }
}

class _AuditModule extends StatelessWidget {
  const _AuditModule();

  @override
  Widget build(BuildContext context) {
    final entries = context.watch<AppStore>().auditEntries;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        const InfoBanner(
          text:
              'La auditoría conserva modificaciones y cancelaciones; ningún movimiento se borra.',
          tone: AppColors.blue,
        ),
        const SizedBox(height: 16),
        for (final entry in entries) ...[
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${shortDate.format(entry.date)} · ${entry.detail} · IP ${entry.ip}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (entry.before != null) ...[
                    const Divider(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'ANTERIOR\n${entry.before}',
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: AppColors.red),
                          ),
                        ),
                        const Icon(Icons.arrow_forward_rounded),
                        Expanded(
                          child: Text(
                            'NUEVO\n${entry.after}',
                            textAlign: TextAlign.end,
                            style: Theme.of(context).textTheme.labelMedium
                                ?.copyWith(color: AppColors.green),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _AlertsModule extends StatefulWidget {
  const _AlertsModule();

  @override
  State<_AlertsModule> createState() => _AlertsModuleState();
}

class _AlertsModuleState extends State<_AlertsModule> {
  String filter = 'Todas';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final alerts = store.alerts;
    final visible =
        filter == 'Todas'
            ? alerts
            : alerts.where((alert) => alert.severity == filter).toList();
    Widget alertItem(ProfitabilityAlert alert) {
      final tone =
          alert.severity == 'Alta'
              ? AppColors.red
              : alert.severity == 'Media'
              ? AppColors.amber
              : AppColors.blue;
      void dismissAlert() {
        final index = store.deleteAlert(alert);
        if (index < 0 || !context.mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('${alert.title} eliminada'),
              action: SnackBarAction(
                label: 'Deshacer',
                onPressed: () => store.restoreAlert(alert, index),
              ),
            ),
          );
      }

      void openAlertDetails() {
        showDialog<void>(
          context: context,
          builder:
              (dialogContext) => AlertDialog(
                title: Text(alert.title),
                content: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusPill(alert.severity, tone),
                      const SizedBox(height: 12),
                      Text(alert.detail),
                      if (alert.observed?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 16),
                        _AlertDetailRow(
                          label: 'Valor observado',
                          value: alert.observed!,
                        ),
                      ],
                      if (alert.threshold?.isNotEmpty ?? false) ...[
                        const SizedBox(height: 8),
                        _AlertDetailRow(
                          label: 'Umbral de referencia',
                          value: alert.threshold!,
                        ),
                      ],
                      if ((alert.referenceType?.isNotEmpty ?? false) ||
                          (alert.referenceId?.isNotEmpty ?? false)) ...[
                        const SizedBox(height: 8),
                        _AlertDetailRow(
                          label: 'Registro relacionado',
                          value: [
                            if (alert.referenceType?.isNotEmpty ?? false)
                              alert.referenceType!,
                            if (alert.referenceId?.isNotEmpty ?? false)
                              '#${alert.referenceId}',
                          ].join(' '),
                        ),
                      ],
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cerrar'),
                  ),
                ],
              ),
        );
      }

      final alertIcon = switch (alert.severity) {
        'Alta' => Icons.error_outline_rounded,
        'Media' => Icons.warning_amber_rounded,
        _ => Icons.info_outline_rounded,
      };
      final refLabel = [
        if (alert.referenceType?.isNotEmpty ?? false) alert.referenceType!,
        if (alert.referenceId?.isNotEmpty ?? false) '#${alert.referenceId}',
      ].join(' ');
      final hasMetrics =
          (alert.observed?.isNotEmpty ?? false) ||
          (alert.threshold?.isNotEmpty ?? false);

      final card = Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openAlertDetails,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: tone.withValues(alpha: .12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(alertIcon, color: tone, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            alert.title,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              StatusPill(alert.severity, tone, icon: alertIcon),
                              if (refLabel.isNotEmpty)
                                Text(
                                  refLabel,
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Quitar alerta',
                      visualDensity: VisualDensity.compact,
                      onPressed: dismissAlert,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        color: AppColors.secondaryInk,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  alert.detail,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                if (hasMetrics) ...[
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.section,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Wrap(
                      spacing: 20,
                      runSpacing: 8,
                      children: [
                        if (alert.observed?.isNotEmpty ?? false)
                          _AlertDetailRow(
                            label: 'Observado',
                            value: alert.observed!,
                          ),
                        if (alert.threshold?.isNotEmpty ?? false)
                          _AlertDetailRow(
                            label: 'Umbral',
                            value: alert.threshold!,
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Ver detalles',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const Spacer(),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: AppColors.tertiaryInk,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
      return Dismissible(
        key: ValueKey(alert.key),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.errorContainer,
            borderRadius: BorderRadius.circular(14),
          ),
          child: const Icon(
            Icons.delete_outline_rounded,
            color: AppColors.red,
            size: 28,
          ),
        ),
        onDismissed: (_) => dismissAlert(),
        child: card,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final value in [
                'Todas',
                'Alta',
                'Media',
                'Baja',
                'Informativa',
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: filter == value,
                    label: Text(value),
                    onSelected: (_) => setState(() => filter = value),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (visible.isEmpty)
          EmptyState(
            title: 'Sin alertas',
            message: 'No hay alertas para esta severidad.',
            actionLabel: 'Ver todas',
            onAction: () => setState(() => filter = 'Todas'),
          )
        else
          for (final alert in visible) ...[
            alertItem(alert),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _AlertDetailRow extends StatelessWidget {
  const _AlertDetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium),
      Text(value),
    ],
  );
}

class _ComparisonModule extends StatefulWidget {
  const _ComparisonModule();

  @override
  State<_ComparisonModule> createState() => _ComparisonModuleState();
}

class _ComparisonModuleState extends State<_ComparisonModule> {
  String? leftCycleId;
  String? rightCycleId;
  String? selectedParcelFilter;

  String _cycleOptionLabel(FarmCycle cycle) {
    final status = cycleStatusStyle(cycle.status).label;
    final title =
        cycle.displayName.isNotEmpty
            ? '${cycle.crop} (${cycle.displayName})'
            : cycle.crop;
    return '$title · ${cycle.parcel} [$status]';
  }

  @override
  Widget build(BuildContext context) {
    final allCycles = context.watch<AppStore>().cycles;
    if (allCycles.length < 2) {
      return EmptyState(
        title: 'Se necesitan dos ciclos',
        message:
            'Cuando haya dos ciclos cargados podrás comparar sus resultados.',
        actionLabel: 'Ver ciclos',
        onAction: () => context.push('/cycles'),
      );
    }
    final parcels = allCycles.map((c) => c.parcel).toSet().toList();
    if (selectedParcelFilter != null &&
        !parcels.contains(selectedParcelFilter)) {
      selectedParcelFilter = null;
    }
    final filteredCycles =
        selectedParcelFilter == null
            ? allCycles
            : allCycles
                .where((c) => c.parcel == selectedParcelFilter)
                .toList();
    final cycles = filteredCycles.length >= 2 ? filteredCycles : allCycles;

    final leftId =
        cycles.any((c) => c.id == leftCycleId) ? leftCycleId! : cycles[0].id;
    final rightId =
        cycles.any((c) => c.id == rightCycleId && c.id != leftId)
            ? rightCycleId!
            : cycles
                .firstWhere((c) => c.id != leftId, orElse: () => cycles[1])
                .id;
    final left = cycles.firstWhere((c) => c.id == leftId);
    final right = cycles.firstWhere((c) => c.id == rightId);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        const InfoBanner(
          title: 'Comparativo entre ciclos',
          text:
              'Selecciona dos ciclos (por ejemplo, de la misma parcela en distintas temporadas) para comparar costos, rendimiento y rentabilidad.',
          tone: AppColors.green,
          icon: Icons.compare_arrows_rounded,
        ),
        if (parcels.length > 1) ...[
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    selected: selectedParcelFilter == null,
                    label: const Text('Todas las parcelas'),
                    onSelected:
                        (_) => setState(() => selectedParcelFilter = null),
                  ),
                ),
                for (final parcelName in parcels)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      selected: selectedParcelFilter == parcelName,
                      label: Text(parcelName),
                      onSelected:
                          (_) => setState(
                            () => selectedParcelFilter = parcelName,
                          ),
                    ),
                  ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: left.id,
                  decoration: const InputDecoration(
                    labelText: 'Ciclo base (izquierda)',
                  ),
                  items: [
                    for (final cycle in cycles)
                      DropdownMenuItem(
                        value: cycle.id,
                        child: Text(
                          _cycleOptionLabel(cycle),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => leftCycleId = value);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: right.id,
                  decoration: const InputDecoration(
                    labelText: 'Ciclo a comparar (derecha)',
                  ),
                  items: [
                    for (final cycle in cycles)
                      DropdownMenuItem(
                        value: cycle.id,
                        child: Text(
                          _cycleOptionLabel(cycle),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => rightCycleId = value);
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                MiniBar(
                  label:
                      'Margen · ${left.displayName.isNotEmpty ? left.displayName : left.crop}',
                  value: '${(left.margin * 100).toStringAsFixed(2)}%',
                  progress: left.margin.clamp(0, 1).toDouble(),
                  color: left.profit < 0 ? AppColors.red : AppColors.green,
                ),
                const SizedBox(height: 16),
                MiniBar(
                  label:
                      'Margen · ${right.displayName.isNotEmpty ? right.displayName : right.crop}',
                  value: '${(right.margin * 100).toStringAsFixed(2)}%',
                  progress: right.margin.clamp(0, 1).toDouble(),
                  color: right.profit < 0 ? AppColors.red : AppColors.green,
                ),
                const Divider(height: 32),
                _ComparisonRow(
                  label: 'Superficie',
                  left: '${left.area.toStringAsFixed(1)} ha',
                  right: '${right.area.toStringAsFixed(1)} ha',
                ),
                _ComparisonRow(
                  label: 'Cosechado',
                  left: '${quantity.format(left.harvestedKg)} kg',
                  right: '${quantity.format(right.harvestedKg)} kg',
                ),
                _ComparisonRow(
                  label: 'Rendimiento / ha',
                  left:
                      '${quantity.format(left.area == 0 ? 0 : left.harvestedKg / left.area)} kg',
                  right:
                      '${quantity.format(right.area == 0 ? 0 : right.harvestedKg / right.area)} kg',
                ),
                _ComparisonRow(
                  label: 'Costo total',
                  left: money.format(left.cost),
                  right: money.format(right.cost),
                ),
                _ComparisonRow(
                  label: 'Costo / kg',
                  left: moneyExact.format(left.costPerKg),
                  right: moneyExact.format(right.costPerKg),
                ),
                _ComparisonRow(
                  label: 'Ingresos',
                  left: money.format(left.income),
                  right: money.format(right.income),
                ),
                _ComparisonRow(
                  label: 'Precio / kg',
                  left: moneyExact.format(left.pricePerKg),
                  right: moneyExact.format(right.pricePerKg),
                ),
                _ComparisonRow(
                  label: 'ROI',
                  left: '${(left.roi * 100).toStringAsFixed(2)}%',
                  right: '${(right.roi * 100).toStringAsFixed(2)}%',
                ),
                _ComparisonRow(
                  label: 'Ganancia',
                  left: money.format(left.profit),
                  right: money.format(right.profit),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ComparisonRow extends StatelessWidget {
  const _ComparisonRow({
    required this.label,
    required this.left,
    required this.right,
  });
  final String label;
  final String left;
  final String right;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          SizedBox(width: 90, child: Text(label)),
          Expanded(
            child: Text(
              left,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.green,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: Text(
              right,
              textAlign: TextAlign.end,
              style: const TextStyle(
                color: AppColors.red,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CategoriesModule extends StatelessWidget {
  const _CategoriesModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final canEdit = store.isAuthenticated && store.role == UserRole.admin;
    final categories = store.catalogs['expenseCategories'] ?? [];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        InfoBanner(
          title:
              canEdit ? 'Administración habilitada' : 'Vista de solo lectura',
          text:
              'Las categorías del sistema no se pueden eliminar. Las personalizadas se pueden quitar si no tienen subcategorías ni gastos registrados.',
          tone: AppColors.blue,
          icon: Icons.account_tree_rounded,
        ),
        const SizedBox(height: 16),
        if (categories.isEmpty)
          const InfoBanner(
            title: 'Sin categorías de gastos',
            text: 'No hay categorías disponibles en el catálogo del servidor.',
            tone: AppColors.amber,
          )
        else
          for (final category in categories) ...[
            _CategoryCard(
              category: category,
              onDelete:
                  (id, name) =>
                      _deleteExpenseCategory(context, store, id, name),
            ),
            const SizedBox(height: 12),
          ],
        if (canEdit) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => _createExpenseCategory(context, store),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Nueva categoría personalizada'),
          ),
        ],
      ],
    );
  }
}

Future<void> _deleteExpenseCategory(
  BuildContext context,
  AppStore store,
  Object? id,
  String name,
) async {
  final categoryId = int.tryParse('$id');
  if (categoryId == null) {
    if (context.mounted) {
      mostrarAlertaError(context, 'No se pudo identificar la categoría.');
    }
    return;
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => AlertDialog(
          title: const Text('Eliminar categoría'),
          content: Text('¿Quieres eliminar la categoría "$name"?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Eliminar'),
            ),
          ],
        ),
  );
  if (confirmed != true || !context.mounted) return;
  try {
    await store.deleteResource('catalogos/categorias-gasto/$categoryId');
    if (context.mounted) {
      if (store.dataError == null) {
        mostrarExito(context, 'Categoría eliminada.');
      } else {
        mostrarAlertaError(context, 'Los datos se guardaron, pero no se pudieron sincronizar con el servidor.');
      }
    }
  } on ApiException catch (error) {
    if (context.mounted) {
      mostrarAlertaError(context, error.message);
    }
  }
}

Future<void> _createExpenseCategory(
  BuildContext context,
  AppStore store,
) async {
  final name = TextEditingController();
  final description = TextEditingController();
  final formKey = GlobalKey<FormState>();
  var isSubcategory = false;
  int? parentCategoryId;
  final parentOptions = <DropdownMenuItem<int>>[];
  final seenParentIds = <int>{};
  for (final cat in store.catalogs['expenseCategories'] ?? const []) {
    final id = int.tryParse('${cat['id'] ?? ''}');
    if (cat['categoriaPadreId'] == null &&
        id != null &&
        seenParentIds.add(id)) {
      parentOptions.add(
        DropdownMenuItem<int>(
          value: id,
          child: Text('${cat['nombre'] ?? 'Categoría #$id'}'),
        ),
      );
    }
  }
  final confirmed = await showDialog<bool>(
    context: context,
    builder:
        (dialogContext) => StatefulBuilder(
          builder:
              (dialogContext, setDialogState) => AlertDialog(
                title: Text(
                  isSubcategory
                      ? 'Nueva subcategoría de gasto'
                      : 'Nueva categoría principal',
                ),
                content: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tipo de registro',
                          style: Theme.of(dialogContext).textTheme.labelMedium,
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            FilterChip(
                              label: const Text('Categoría principal'),
                              selected: !isSubcategory,
                              onSelected:
                                  (_) => setDialogState(() {
                                    isSubcategory = false;
                                    parentCategoryId = null;
                                  }),
                            ),
                            if (parentOptions.isNotEmpty)
                              FilterChip(
                                label: const Text('Subcategoría'),
                                selected: isSubcategory,
                                onSelected:
                                    (_) => setDialogState(() {
                                      isSubcategory = true;
                                    }),
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isSubcategory
                              ? 'Se agrupará dentro de la categoría padre elegida (máximo 2 niveles).'
                              : 'Creas una categoría principal nueva para tu empresa; luego podrás agregarle subcategorías.',
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                        if (isSubcategory && parentOptions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<int>(
                            initialValue: parentCategoryId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Categoría padre *',
                            ),
                            items: parentOptions,
                            onChanged:
                                (value) => setDialogState(
                                  () => parentCategoryId = value,
                                ),
                            validator:
                                (value) =>
                                    isSubcategory && value == null
                                        ? 'Elige una categoría principal.'
                                        : null,
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: name,
                          maxLength: 100,
                          decoration: InputDecoration(
                            labelText:
                                isSubcategory
                                    ? 'Nombre de la subcategoría *'
                                    : 'Nombre de la categoría *',
                            hintText:
                                isSubcategory
                                    ? 'Ej. Herbicidas selectivos'
                                    : 'Ej. Fitosanitarios',
                          ),
                          validator:
                              (value) =>
                                  (value ?? '').trim().length < 2
                                      ? 'Escribe al menos 2 caracteres.'
                                      : null,
                        ),
                        const SizedBox(height: 8),
                        TextFormField(
                          controller: description,
                          maxLength: 255,
                          decoration: InputDecoration(
                            labelText: 'Descripción (opcional)',
                            hintText:
                                isSubcategory
                                    ? 'Ej. Aplicación para control de maleza'
                                    : 'Ej. Insumos de protección vegetal',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancelar'),
                  ),
                  FilledButton(
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(dialogContext, true);
                      }
                    },
                    child: const Text('Guardar'),
                  ),
                ],
              ),
        ),
  );
  if (confirmed == true && context.mounted) {
    try {
      await store.createResource(
        'catalogos/categorias-gasto',
        body: {
          'nombre': name.text.trim(),
          if (description.text.trim().isNotEmpty)
            'descripcion': description.text.trim(),
          if (isSubcategory && parentCategoryId != null)
            'categoriaPadreId': parentCategoryId,
        },
      );
      if (context.mounted) {
        if (store.dataError == null) {
          mostrarExito(context, 'Datos guardados con éxito.');
        } else {
          mostrarAlertaError(context, 'Los datos se guardaron, pero no se pudieron sincronizar con el servidor.');
        }
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        mostrarAlertaError(context, error.message);
      }
    }
  }
  name.dispose();
  description.dispose();
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.category, required this.onDelete});

  final Map<String, dynamic> category;
  final void Function(Object? id, String name) onDelete;

  @override
  Widget build(BuildContext context) {
    final title = '${category['nombre']}';
    final description = '${category['descripcion'] ?? ''}'.trim();
    final children = category['subcategorias'];
    final isCustom = category['esPersonalizada'] == true;
    return Card(
      child: ExpansionTile(
        leading: const IconBox(Icons.account_tree_rounded),
        title: Text(title),
        subtitle: description.isEmpty ? null : Text(description),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isCustom)
              IconButton(
                tooltip: 'Eliminar categoría personalizada',
                onPressed: () => onDelete(category['id'], title),
                icon: const Icon(Icons.delete_outline_rounded),
              ),
            const Icon(Icons.expand_more_rounded),
          ],
        ),
        children: [
          if (children is List)
            for (final child in children.whereType<Map>())
              Builder(
                builder: (context) {
                  final childDesc = '${child['descripcion'] ?? ''}'.trim();
                  return ListTile(
                    contentPadding: const EdgeInsets.only(left: 72, right: 16),
                    title: Text('${child['nombre']}'),
                    subtitle: childDesc.isEmpty ? null : Text(childDesc),
                    trailing:
                        child['esPersonalizada'] == true
                            ? IconButton(
                              tooltip: 'Eliminar subcategoría personalizada',
                              onPressed:
                                  () => onDelete(
                                    child['id'],
                                    '${child['nombre']}',
                                  ),
                              icon: const Icon(Icons.delete_outline_rounded),
                            )
                                : const Icon(Icons.drag_handle_rounded),
                      );
                    },
                  ),
            ],
          ),
        );
      }
    }

class _CropsModule extends StatelessWidget {
  const _CropsModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final isAdmin = store.role == UserRole.admin;
    final crops = store.catalogs['crops'] ?? const <Map<String, dynamic>>[];

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 16, 16, isAdmin ? 96 : 24),
      children: [
        InfoBanner(
          icon: Icons.grass_outlined,
          tone: AppColors.green,
          title: 'Catálogo de cultivos y variedades',
          text:
              isAdmin
                  ? 'Consulta tus cultivos, despliega cada tarjeta para agregar o revisar sus variedades, o registra un cultivo nuevo.'
                  : 'Catálogo de cultivos y variedades habilitados para los ciclos de tu empresa.',
        ),
        const SizedBox(height: 16),
        for (final crop in crops)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: _CropCard(
              crop: crop,
              varieties: _varietiesForCrop(store, crop),
              canManage: isAdmin,
              onAddVariety: (cropId) {
                showCreateVarietySheet(
                  context,
                  store,
                  initialCropId: cropId,
                  lockCrop: true,
                );
              },
              onDeleteCrop: (id, name) async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder:
                      (dialogContext) => AlertDialog(
                        title: const Text('Eliminar cultivo'),
                        content: Text(
                          'Se dará de baja el cultivo "$name" y sus variedades personalizadas si no tienen ciclos asociados.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('Eliminar'),
                          ),
                        ],
                      ),
                );
                if (ok != true || !context.mounted) return;
                try {
                  await store.deleteResource('catalogos/cultivos/$id');
                  if (!context.mounted) return;
                  mostrarExito(context, 'Cultivo eliminado');
                } catch (error) {
                  if (!context.mounted) return;
                  final msg =
                      error is ApiException ? error.message : '$error';
                      mostrarAlertaError(context, msg);
                }
              },
              onDeleteVariety: (id, name) async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder:
                      (dialogContext) => AlertDialog(
                        title: const Text('Eliminar variedad'),
                        content: Text(
                          'Se dará de baja la variedad "$name" si no tiene ciclos asociados.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogContext, false),
                            child: const Text('Cancelar'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(dialogContext, true),
                            child: const Text('Eliminar'),
                          ),
                        ],
                      ),
                );
                if (ok != true || !context.mounted) return;
                try {
                  await store.deleteResource('catalogos/variedades/$id');
                  if (!context.mounted) return;
                  mostrarExito(context, 'Variedad eliminada');
                } catch (error) {
                  if (!context.mounted) return;
                  final msg =
                      error is ApiException ? error.message : '$error';
                      mostrarAlertaError(context, msg);
                }
              },
            ),
          ),
      ],
    );
  }

  List<Map<String, dynamic>> _varietiesForCrop(
    AppStore store,
    Map<String, dynamic> crop,
  ) {
    final embedded = crop['variedades'];
    if (embedded is List && embedded.isNotEmpty) {
      return embedded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    final cropId = '${crop['id']}';
    final allVarieties =
        store.catalogs['varieties'] ?? const <Map<String, dynamic>>[];
    return allVarieties.where((v) => '${v['cultivoId']}' == cropId).toList();
  }
}

class _CropCard extends StatelessWidget {
  const _CropCard({
    required this.crop,
    required this.varieties,
    required this.canManage,
    required this.onAddVariety,
    required this.onDeleteCrop,
    required this.onDeleteVariety,
  });

  final Map<String, dynamic> crop;
  final List<Map<String, dynamic>> varieties;
  final bool canManage;
  final ValueChanged<int> onAddVariety;
  final void Function(dynamic id, String name) onDeleteCrop;
  final void Function(dynamic id, String name) onDeleteVariety;

  @override
  Widget build(BuildContext context) {
    final isCustomCrop = crop['esPersonalizado'] == true;
    final cropDesc = '${crop['descripcion'] ?? ''}'.trim();
    final countLabel =
        varieties.length == 1
            ? '1 variedad disponible'
            : '${varieties.length} variedades disponibles';
    final subtitleText =
        cropDesc.isEmpty ? countLabel : '$cropDesc · $countLabel';
    final cropId =
        crop['id'] is int
            ? crop['id'] as int
            : int.tryParse('${crop['id']}');

    return Card(
      child: ExpansionTile(
        leading: const IconBox(Icons.grass_outlined),
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${crop['nombre']}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (isCustomCrop)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: StatusPill('Propio', AppColors.green),
              ),
            if (canManage && isCustomCrop)
              IconButton(
                tooltip: 'Eliminar cultivo personalizado',
                onPressed: () => onDeleteCrop(crop['id'], '${crop['nombre']}'),
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
              ),
          ],
        ),
        subtitle: Text(
          subtitleText,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        children: [
          for (final variety in varieties)
            Builder(
              builder: (context) {
                final varDesc = '${variety['descripcion'] ?? ''}'.trim();
                final days = variety['duracionCicloDias'];
                final daysLabel =
                    days != null
                        ? 'Duración estimada: $days días'
                        : 'Duración abierta';
                final fullSubtitle =
                    varDesc.isEmpty ? daysLabel : '$daysLabel · $varDesc';
                final isCustomVariety = variety['esPersonalizada'] == true;

                return ListTile(
                  contentPadding: const EdgeInsets.only(left: 72, right: 16),
                  title: Text('${variety['nombre']}'),
                  subtitle: Text(fullSubtitle),
                  trailing:
                      canManage && isCustomVariety
                          ? IconButton(
                            tooltip: 'Eliminar variedad personalizada',
                            onPressed:
                                () => onDeleteVariety(
                                  variety['id'],
                                  '${variety['nombre']}',
                                ),
                            icon: const Icon(Icons.delete_outline_rounded),
                          )
                          : const Icon(
                            Icons.spa_outlined,
                            size: 18,
                            color: AppColors.tertiaryInk,
                          ),
                );
              },
            ),
          if (canManage && cropId != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: 60, right: 16, bottom: 8),
                child: TextButton.icon(
                  onPressed: () => onAddVariety(cropId),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text('Agregar variedad a ${crop['nombre']}'),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Future<String?> showCreateCropSheet(
  BuildContext context,
  AppStore store,
) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (_) => _CreateCropSheet(store: store),
  );
}

class _CreateCropSheet extends StatefulWidget {
  const _CreateCropSheet({required this.store});

  final AppStore store;

  @override
  State<_CreateCropSheet> createState() => _CreateCropSheetState();
}

class _CreateCropSheetState extends State<_CreateCropSheet> {
  final _cropNameCtrl = TextEditingController();
  final _varietyNameCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  bool _isSaving = false;
  String? _inlineError;

  @override
  void dispose() {
    _cropNameCtrl.dispose();
    _varietyNameCtrl.dispose();
    _durationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final cropName = _cropNameCtrl.text.trim();
    final varietyName = _varietyNameCtrl.text.trim();
    final durationText = _durationCtrl.text.trim();
    final descText = _descCtrl.text.trim();

    if (cropName.length < 2) {
      setState(() {
        _inlineError = 'Ingresa el nombre del cultivo (mínimo 2 caracteres).';
      });
      return;
    }
    if (varietyName.length < 2) {
      setState(() {
        _inlineError =
            'Ingresa la variedad o semilla inicial (por ejemplo "Criollo" o "Estándar").';
      });
      return;
    }
    int? durationDays;
    if (durationText.isNotEmpty) {
      durationDays = int.tryParse(durationText);
      if (durationDays == null || durationDays < 1 || durationDays > 3650) {
        setState(() {
          _inlineError = 'La duración debe ser un número entre 1 y 3650 días.';
        });
        return;
      }
    }

    setState(() {
      _isSaving = true;
      _inlineError = null;
    });

    try {
      final created = await widget.store.createResource(
        'catalogos/cultivos',
        body: {
          'nombre': cropName,
          'variedadInicial': varietyName,
          if (durationDays != null) 'duracionCicloDias': durationDays,
          if (descText.isNotEmpty) 'descripcion': descText,
        },
      );
      if (!mounted) return;
      final createdVars = created['variedades'];
      final createdVarId =
          createdVars is List && createdVars.isNotEmpty && createdVars.first is Map
              ? '${(createdVars.first as Map)['id'] ?? ''}'
              : '';
      Navigator.pop(context, createdVarId.isEmpty ? null : createdVarId);
      mostrarExito(context, 'Cultivo y variedad registrados');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _inlineError = error is ApiException ? error.message : '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Nuevo cultivo',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            'Registra un cultivo para tu empresa junto con su variedad o semilla inicial para usarlo al abrir ciclos.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_inlineError != null) ...[
            InfoBanner(
              text: _inlineError!,
              tone: AppColors.red,
              icon: Icons.error_outline_rounded,
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _cropNameCtrl,
            enabled: !_isSaving,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Cultivo *',
              hintText: 'Ej. Pepino, Fresa, Sorgo',
              helperText: 'Nombre general de lo que vas a cultivar.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _varietyNameCtrl,
            enabled: !_isSaving,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Semilla o variedad inicial *',
              hintText: 'Ej. Poinsett 76, Criollo o Estándar',
              helperText:
                  'Tipo específico de este cultivo. Si no manejas variedades aún, escribe "Criollo" o "Estándar".',
              helperMaxLines: 3,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _durationCtrl,
            enabled: !_isSaving,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Duración aproximada en días (opcional)',
              hintText: 'Ej. 90',
              helperText:
                  'Sirve para sugerir automáticamente la fecha estimada de cosecha.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _descCtrl,
            enabled: !_isSaving,
            maxLength: 255,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notas o descripción (opcional)',
              hintText: 'Ej. Siembra en invernadero o temporal',
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _isSaving ? null : _submit,
                  child: Text(_isSaving ? 'Guardando...' : 'Guardar cultivo'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<String?> showCreateVarietySheet(
  BuildContext context,
  AppStore store, {
  int? initialCropId,
  bool lockCrop = false,
}) async {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerLow,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder:
        (_) => _CreateVarietySheet(
          store: store,
          initialCropId: initialCropId,
          lockCrop: lockCrop,
        ),
  );
}

class _CreateVarietySheet extends StatefulWidget {
  const _CreateVarietySheet({
    required this.store,
    this.initialCropId,
    this.lockCrop = false,
  });

  final AppStore store;
  final int? initialCropId;
  final bool lockCrop;

  @override
  State<_CreateVarietySheet> createState() => _CreateVarietySheetState();
}

class _CreateVarietySheetState extends State<_CreateVarietySheet> {
  final _varietyNameCtrl = TextEditingController();
  final _durationCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  int? _selectedCropId;
  bool _isSaving = false;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    final crops = widget.store.catalogs['crops'] ?? const [];
    _selectedCropId =
        widget.initialCropId ??
        (crops.isNotEmpty
            ? (crops.first['id'] is int
                ? crops.first['id'] as int
                : int.tryParse('${crops.first['id']}'))
            : null);
  }

  @override
  void dispose() {
    _varietyNameCtrl.dispose();
    _durationCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSaving) return;
    final varietyName = _varietyNameCtrl.text.trim();
    final durationText = _durationCtrl.text.trim();
    final descText = _descCtrl.text.trim();

    if (_selectedCropId == null) {
      setState(() {
        _inlineError = 'Selecciona un cultivo.';
      });
      return;
    }
    if (varietyName.length < 2) {
      setState(() {
        _inlineError = 'Ingresa el nombre de la variedad (mínimo 2 caracteres).';
      });
      return;
    }
    int? durationDays;
    if (durationText.isNotEmpty) {
      durationDays = int.tryParse(durationText);
      if (durationDays == null || durationDays < 1 || durationDays > 3650) {
        setState(() {
          _inlineError = 'La duración debe ser un número entre 1 y 3650 días.';
        });
        return;
      }
    }

    setState(() {
      _isSaving = true;
      _inlineError = null;
    });

    try {
      final created = await widget.store.createResource(
        'catalogos/cultivos/$_selectedCropId/variedades',
        body: {
          'nombre': varietyName,
          if (durationDays != null) 'duracionCicloDias': durationDays,
          if (descText.isNotEmpty) 'descripcion': descText,
        },
      );
      if (!mounted) return;
      final createdVarId = '${created['id'] ?? ''}';
      Navigator.pop(context, createdVarId.isEmpty ? null : createdVarId);
      mostrarExito(context, 'Variedad registrada');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _inlineError = error is ApiException ? error.message : '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final crops =
        widget.store.catalogs['crops'] ?? const <Map<String, dynamic>>[];
    String? lockedCropName;
    if (widget.lockCrop && _selectedCropId != null) {
      for (final c in crops) {
        final cid = c['id'] is int ? c['id'] as int : int.tryParse('${c['id']}');
        if (cid == _selectedCropId) {
          lockedCropName = '${c['nombre']}';
          break;
        }
      }
    }

    final bottomInset = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 4, 20, bottomInset + 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Nueva variedad',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(
            lockedCropName != null
                ? 'Agrega una semilla o variedad nueva dentro de "$lockedCropName".'
                : 'Agrega una semilla o variedad nueva a un cultivo de tu catálogo.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          if (_inlineError != null) ...[
            InfoBanner(
              text: _inlineError!,
              tone: AppColors.red,
              icon: Icons.error_outline_rounded,
            ),
            const SizedBox(height: 12),
          ],
          if (!widget.lockCrop || lockedCropName == null) ...[
            DropdownButtonFormField<int>(
              initialValue: _selectedCropId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Cultivo al que pertenece *',
              ),
              items: [
                for (final c in crops)
                  if ((c['id'] is int
                          ? c['id'] as int
                          : int.tryParse('${c['id']}')) !=
                      null)
                    DropdownMenuItem(
                      value:
                          c['id'] is int
                              ? c['id'] as int
                              : int.parse('${c['id']}'),
                      child: Text(
                        '${c['nombre']}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
              ],
              onChanged:
                  _isSaving
                      ? null
                      : (val) => setState(() => _selectedCropId = val),
            ),
            const SizedBox(height: 14),
          ],
          TextField(
            controller: _varietyNameCtrl,
            enabled: !_isSaving,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Nombre de la variedad o semilla *',
              hintText: 'Ej. Roma, Bola, Criollo',
              helperText:
                  'Nombre específico de esta variante para elegirla al crear ciclos.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _durationCtrl,
            enabled: !_isSaving,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Duración aproximada en días (opcional)',
              hintText: 'Ej. 90',
              helperText:
                  'Sirve para sugerir automáticamente la fecha estimada de cosecha.',
              helperMaxLines: 2,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _descCtrl,
            enabled: !_isSaving,
            maxLength: 255,
            minLines: 1,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notas o descripción (opcional)',
              hintText: 'Ej. Resistente a heladas tempranas',
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _isSaving ? null : () => Navigator.pop(context),
                  child: const Text('Cancelar'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _isSaving ? null : _submit,
                  child: Text(_isSaving ? 'Guardando...' : 'Guardar variedad'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SuppliersModule extends StatelessWidget {
  const _SuppliersModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final suppliers = store.suppliers;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        const InfoBanner(
          title: 'Proveedores activos',
          text:
              'Consulta saldo e historial; desactivar conserva todas las compras.',
          tone: AppColors.green,
          icon: Icons.storefront_rounded,
        ),
        const SizedBox(height: 16),
        if (suppliers.isEmpty)
          EmptyState(
            title: 'Aún no hay proveedores',
            message:
                'Agrega proveedores para seleccionarlos al registrar gastos.',
            actionLabel: 'Agregar proveedor',
            onAction: () => context.push('/catalog-form/supplier'),
          )
        else
          Card(
            child: Column(
              children: [
                for (final supplier in suppliers)
                  ListTile(
                    leading: const IconBox(Icons.storefront_rounded),
                    title: Text(supplier.name),
                    subtitle: Text(
                      '${supplier.rfc.isEmpty ? 'Sin RFC' : supplier.rfc}'
                      '${supplier.address.isEmpty ? '' : ' · ${supplier.address}'}\n'
                      '${supplier.phone.isEmpty ? 'Sin teléfono' : supplier.phone} · '
                      '${supplier.email.isEmpty ? 'Sin correo' : supplier.email}',
                    ),
                    trailing:
                        store.isAuthenticated
                            ? PopupMenuButton<String>(
                              tooltip: 'Acciones del proveedor',
                              onSelected: (value) {
                                if (value == 'edit') {
                                  context.push(
                                    '/catalog-form/supplier?id=${supplier.id}',
                                  );
                                } else if (value == 'delete') {
                                  _deleteResource(
                                    context,
                                    store,
                                    path: 'proveedores/${supplier.id}',
                                    label: 'proveedor',
                                  );
                                }
                              },
                              itemBuilder:
                                  (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Text('Editar'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Dar de baja'),
                                    ),
                                  ],
                            )
                            : PopupMenuButton<String>(
                              tooltip: 'Acciones del proveedor',
                              onSelected: (value) {
                                if (value == 'toggle') {
                                  store.togglePartner(supplier);
                                }
                              },
                              itemBuilder:
                                  (_) => [
                                    PopupMenuItem(
                                      value: 'toggle',
                                      child: ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: Icon(
                                          supplier.active
                                              ? Icons.visibility_off_rounded
                                              : Icons.visibility_rounded,
                                        ),
                                        title: Text(
                                          supplier.active
                                              ? 'Desactivar'
                                              : 'Reactivar',
                                        ),
                                      ),
                                    ),
                                  ],
                              child: StatusPill(
                                supplier.active ? 'Activo' : 'Inactivo',
                                supplier.active
                                    ? AppColors.green
                                    : AppColors.tertiaryInk,
                                icon:
                                    supplier.active
                                        ? Icons.verified_rounded
                                        : Icons.pause_circle_rounded,
                              ),
                            ),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => context.push('/catalog-form/supplier'),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Agregar proveedor'),
        ),
      ],
    );
  }
}

class _ReportsModule extends StatefulWidget {
  const _ReportsModule();

  @override
  State<_ReportsModule> createState() => _ReportsModuleState();
}

class _ReportsModuleState extends State<_ReportsModule> {
  String? selectedCycleId;
  String selectedFormat = 'pdf';

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final cycles = store.cycles;
    final activeSelection =
        cycles.any((cycle) => cycle.id == selectedCycleId)
            ? selectedCycleId
            : null;
    final visibleCycles =
        activeSelection == null
            ? cycles
            : cycles.where((cycle) => cycle.id == activeSelection).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (cycles.isNotEmpty)
          Builder(
            builder: (context) {
              String cycleOptionText(FarmCycle cycle) =>
                  cycle.displayName.isEmpty
                      ? '${cycle.crop} · ${cycle.parcel}'
                      : '${cycle.crop} (${cycle.displayName}) · ${cycle.parcel}';

              final allLabels = [
                'Todos los ciclos',
                for (final cycle in cycles) cycleOptionText(cycle),
              ];

              return DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: activeSelection,
                decoration: const InputDecoration(
                  labelText: 'Filtrar por ciclo (o ver todos)',
                ),
                selectedItemBuilder:
                    (context) => [
                      for (final label in allLabels)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: ClipRect(
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Text(
                                label,
                                maxLines: 1,
                                softWrap: false,
                              ),
                            ),
                          ),
                        ),
                    ],
                items: [
                  const DropdownMenuItem<String>(
                    value: null,
                    child: Text(
                      'Todos los ciclos',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  for (final cycle in cycles)
                    DropdownMenuItem(
                      value: cycle.id,
                      child: Text(
                        cycleOptionText(cycle),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => selectedCycleId = value),
              );
            },
          ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: selectedFormat,
          decoration: const InputDecoration(labelText: 'Formato de descarga'),
          items: const [
            DropdownMenuItem(value: 'pdf', child: Text('PDF')),
            DropdownMenuItem(value: 'xlsx', child: Text('Excel (XLSX)')),
            DropdownMenuItem(value: 'csv', child: Text('CSV')),
          ],
          onChanged:
              (value) => setState(() {
                if (value != null) selectedFormat = value;
              }),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed:
                  () => _downloadReport(
                    context,
                    path: 'reportes/exportaciones/rentabilidad',
                    format: selectedFormat,
                  ),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Exportar rentabilidad'),
            ),
            OutlinedButton.icon(
              onPressed:
                  () => _downloadReport(
                    context,
                    path: 'reportes/exportaciones/cuentas-por-cobrar',
                    format: selectedFormat,
                  ),
              icon: const Icon(Icons.download_rounded),
              label: const Text('Exportar cartera'),
            ),
            if (activeSelection != null) ...[
              OutlinedButton.icon(
                onPressed:
                    () => _downloadReport(
                      context,
                      path: 'reportes/exportaciones/ciclos/$activeSelection',
                      format: selectedFormat,
                    ),
                icon: const Icon(Icons.download_rounded),
                label: const Text('Exportar ciclo'),
              ),
              Builder(
                builder: (context) {
                  final selected = cycles.firstWhere(
                    (cycle) => cycle.id == activeSelection,
                  );
                  final parcelId = selected.parcelId;
                  if (parcelId == null) return const SizedBox.shrink();
                  return OutlinedButton.icon(
                    onPressed:
                        () => _downloadReport(
                          context,
                          path:
                              'reportes/exportaciones/parcelas/$parcelId/comparativo',
                          format: selectedFormat,
                        ),
                    icon: const Icon(Icons.download_rounded),
                    label: const Text('Exportar comparativo de parcela'),
                  );
                },
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        const InfoBanner(
          title: 'Indicadores sincronizados',
          text:
              'Los indicadores se calculan con ciclos, gastos, cosechas y ventas recibidos del servidor.',
          tone: AppColors.blue,
          icon: Icons.ios_share_rounded,
        ),
        const SizedBox(height: 12),
        if (visibleCycles.isEmpty)
          EmptyState(
            title: 'Sin ciclos para reportar',
            message: 'Los reportes aparecerán cuando la API devuelva ciclos.',
            actionLabel: 'Ver ciclos',
            onAction: () => context.push('/cycles'),
          )
        else
          for (final cycle in visibleCycles) ...[
            Card(
              child: Column(
                children: [
                  Builder(
                    builder: (context) {
                      final cycleStatus = cycleStatusStyle(cycle.status);
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const IconBox(Icons.assessment_rounded),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.centerLeft,
                                    child: StatusPill(
                                      cycleStatus.label,
                                      cycleStatus.color,
                                      icon: cycleStatus.icon,
                                    ),
                                  ),
                                ),
                                if (activeSelection == null)
                                  TextButton(
                                    onPressed:
                                        () => setState(
                                          () => selectedCycleId = cycle.id,
                                        ),
                                    child: const Text('Ver desglose'),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              '${cycle.crop} · ${cycle.parcel}',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            if (cycle.displayName.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                cycle.displayName,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                  const Divider(height: 12),
                  _DetailValueTile(
                    label: 'Superficie sembrada',
                    value: '${cycle.area} ha',
                  ),
                  _DetailValueTile(
                    label: 'Costo total',
                    value: money.format(cycle.cost),
                  ),
                  _DetailValueTile(
                    label: 'Ingresos facturados',
                    value: money.format(cycle.income),
                  ),
                  _DetailValueTile(
                    label: 'Ganancia / Pérdida',
                    value: money.format(cycle.profit),
                  ),
                  _DetailValueTile(
                    label: 'Margen / ROI',
                    value:
                        '${(cycle.margin * 100).toStringAsFixed(1)}% · ${(cycle.roi * 100).toStringAsFixed(1)}%',
                  ),
                  _DetailValueTile(
                    label: 'Cosechado / Disponible',
                    value:
                        '${quantity.format(cycle.harvestedKg)} / ${quantity.format(store.availableKg(cycle))} kg',
                  ),
                  _DetailValueTile(
                    label: 'Costo por kg / Precio promedio',
                    value:
                        '${moneyExact.format(cycle.costPerKg)} / ${moneyExact.format(cycle.pricePerKg)}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        if (activeSelection != null) ...[
          const SizedBox(height: 8),
          _CycleAnalyticsBreakdown(
            key: ValueKey('analytics-$activeSelection'),
            store: store,
            cycleId: activeSelection,
          ),
        ],
      ],
    );
  }
}

class _CycleAnalyticsBreakdown extends StatefulWidget {
  const _CycleAnalyticsBreakdown({
    required this.store,
    required this.cycleId,
    super.key,
  });

  final AppStore store;
  final String cycleId;

  @override
  State<_CycleAnalyticsBreakdown> createState() =>
      _CycleAnalyticsBreakdownState();
}

class _CycleAnalyticsBreakdownState extends State<_CycleAnalyticsBreakdown> {
  late Future<
    (
      List<Map<String, dynamic>>,
      List<Map<String, dynamic>>,
      List<Map<String, dynamic>>,
    )
  >
  _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<
    (
      List<Map<String, dynamic>>,
      List<Map<String, dynamic>>,
      List<Map<String, dynamic>>,
    )
  >
  _load() async {
    Future<List<Map<String, dynamic>>> safeList(String subPath) async {
      try {
        return await widget.store.listResource(
          'reportes/ciclos/${widget.cycleId}/$subPath',
        );
      } on ApiException {
        return const [];
      }
    }

    final results = await Future.wait([
      safeList('costos-por-categoria'),
      safeList('costos-por-actividad'),
      safeList('mermas'),
    ]);
    return (results[0], results[1], results[2]);
  }

  double _num(Object? raw) => double.tryParse('${raw ?? 0}') ?? 0;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<
      (
        List<Map<String, dynamic>>,
        List<Map<String, dynamic>>,
        List<Map<String, dynamic>>,
      )
    >(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snapshot.data;
        final byCategory = data?.$1 ?? const [];
        final byActivity = data?.$2 ?? const [];
        final losses = data?.$3 ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionTitle('Costos por categoría'),
            const SizedBox(height: 12),
            if (byCategory.isEmpty)
              const InfoBanner(
                title: 'Sin gastos por categoría',
                text: 'Este ciclo aún no registra gastos categorizados.',
                tone: AppColors.blue,
              )
            else
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      for (var i = 0; i < byCategory.length; i++) ...[
                        Builder(
                          builder: (context) {
                            final row = byCategory[i];
                            final name =
                                '${row['categoriaRaiz'] ?? row['categoria'] ?? 'Categoría'}';
                            final amount = _num(row['monto']);
                            final pct = _num(row['porcentaje']);
                            return MiniBar(
                              label: '$name (${pct.toStringAsFixed(1)}%)',
                              value: moneyExact.format(amount),
                              progress: (pct / 100).clamp(0.0, 1.0),
                              color: AppColors.earth,
                            );
                          },
                        ),
                        if (i < byCategory.length - 1)
                          const SizedBox(height: 14),
                      ],
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 20),
            const SectionTitle('Costos y horas por actividad'),
            const SizedBox(height: 12),
            if (byActivity.isEmpty)
              const InfoBanner(
                title: 'Sin actividades registradas',
                text:
                    'Cuando se registren labores y gastos vinculados a ellas, verás su costo acumulado aquí.',
                tone: AppColors.blue,
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < byActivity.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final row = byActivity[i];
                          final name = '${row['tipoActividad'] ?? 'Actividad'}';
                          final count = row['numeroActividades'] ?? 0;
                          final hours = _num(row['horasTotales']);
                          final cost = _num(row['costoTotal']);
                          return ListTile(
                            leading: const IconBox(Icons.agriculture_rounded),
                            title: Text(name),
                            subtitle: Text(
                              '$count labores · ${quantity.format(hours)} h trabajadas',
                            ),
                            trailing: Text(
                              moneyExact.format(cost),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                      if (i < byActivity.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 20),
            const SectionTitle('Desglose de mermas'),
            const SizedBox(height: 12),
            if (losses.isEmpty)
              const InfoBanner(
                title: 'Sin mermas en este ciclo',
                text: 'No se han registrado pérdidas en campo ni poscosecha.',
                tone: AppColors.green,
              )
            else
              Card(
                child: Column(
                  children: [
                    for (var i = 0; i < losses.length; i++) ...[
                      Builder(
                        builder: (context) {
                          final row = losses[i];
                          final reason = '${row['motivo'] ?? 'Merma'}';
                          final stage = '${row['etapa'] ?? ''}'.toUpperCase();
                          final kg = _num(row['kgMerma']);
                          final stageLabel = switch (stage) {
                            'CAMPO' => 'En campo (no resta stock)',
                            'POSCOSECHA' => 'Poscosecha (resta stock)',
                            'TRANSPORTE' => 'Transporte (resta stock)',
                            'ALMACEN' => 'Almacén (resta stock)',
                            _ => stage,
                          };
                          return ListTile(
                            leading: const IconBox(
                              Icons.compost_rounded,
                              color: AppColors.earth,
                            ),
                            title: Text(reason),
                            subtitle: Text(stageLabel),
                            trailing: Text(
                              '${quantity.format(kg)} kg',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          );
                        },
                      ),
                      if (i < losses.length - 1) const Divider(height: 1),
                    ],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _CompanyModule extends StatelessWidget {
  const _CompanyModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final company = store.companyProfile;
    final plan = company?['plan'];
    final quotas = company?['cuotas'];
    final planName = plan is Map ? '${plan['nombre']}' : 'Plan';
    final maxUsers =
        quotas is Map ? int.tryParse('${quotas['maxUsuarios']}') ?? 0 : 0;
    final activeUsers =
        quotas is Map ? int.tryParse('${quotas['usuariosActivos']}') ?? 0 : 0;
    final maxParcels =
        quotas is Map ? int.tryParse('${quotas['maxParcelas']}') ?? 0 : 0;
    final activeParcels =
        quotas is Map ? int.tryParse('${quotas['parcelasActivas']}') ?? 0 : 0;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        if (company == null)
          InfoBanner(
            title: 'Datos de empresa no disponibles',
            text:
                store.dataError ??
                'Inicia sesión como administrador para consultar la empresa.',
            tone: AppColors.amber,
          )
        else ...[
          HeroCard(
            eyebrow: 'Suscripción · ${company['estadoSuscripcion'] ?? '—'}',
            value: planName,
            subtitle:
                plan is Map
                    ? '\$${plan['precioMensual'] ?? '—'} MXN / mes'
                    : 'Información del plan',
          ),
          const SizedBox(height: 20),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const IconBox(Icons.apartment_rounded),
                  title: Text('${company['nombre'] ?? 'Empresa'}'),
                  subtitle: Text('${company['razonSocial'] ?? ''}'),
                ),
                _DetailValueTile(
                  icon: Icons.alternate_email_rounded,
                  label: 'Correo',
                  value: '${company['correo'] ?? '—'}',
                ),
                _DetailValueTile(
                  icon: Icons.badge_rounded,
                  label: 'RFC',
                  value: '${company['rfc'] ?? '—'}',
                ),
                _DetailValueTile(
                  icon: Icons.currency_exchange_rounded,
                  label: 'Moneda',
                  value: '${company['moneda'] ?? '—'}',
                ),
                if (company['telefono'] != null)
                  _DetailValueTile(
                    icon: Icons.phone_rounded,
                    label: 'Teléfono',
                    value: '${company['telefono']}',
                  ),
                if (company['direccion'] != null)
                  _DetailValueTile(
                    icon: Icons.location_on_rounded,
                    label: 'Dirección',
                    value: '${company['direccion']}',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SectionTitle(
            'Límites del plan',
            action: TextButton(
              onPressed: () => _editCompany(context, store, company),
              child: const Text('Editar datos'),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  MiniBar(
                    label: 'Usuarios',
                    value: '$activeUsers / $maxUsers',
                    progress: maxUsers == 0 ? 0 : activeUsers / maxUsers,
                  ),
                  const SizedBox(height: 16),
                  MiniBar(
                    label: 'Parcelas',
                    value: '$activeParcels / $maxParcels',
                    progress: maxParcels == 0 ? 0 : activeParcels / maxParcels,
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

Future<void> _editCompany(
  BuildContext context,
  AppStore store,
  Map<String, dynamic> company,
) async {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController(text: '${company['nombre'] ?? ''}');
  final legalName = TextEditingController(
    text: '${company['razonSocial'] ?? ''}',
  );
  final email = TextEditingController(text: '${company['correo'] ?? ''}');
  final phone = TextEditingController(
    text: normalizePhoneNumber('${company['telefono'] ?? ''}'),
  );
  final address = TextEditingController(text: '${company['direccion'] ?? ''}');
  final confirmed = await showDialog<bool>(
    context: context,
    useSafeArea: true,
    builder:
        (dialogContext) => AlertDialog(
          title: const Text('Editar empresa'),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Form(
                key: formKey,
                autovalidateMode: AutovalidateMode.onUserInteraction,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Nombre comercial',
                      ),
                      validator:
                          (value) =>
                              (value ?? '').trim().length < 3
                                  ? 'Escribe al menos 3 caracteres.'
                                  : null,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: legalName,
                      decoration: const InputDecoration(
                        labelText: 'Razón social',
                      ),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(labelText: 'Correo'),
                      validator:
                          (value) =>
                              validateEmailAddress(value, required: true),
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      maxLength: 10,
                      decoration: const InputDecoration(
                        labelText: 'Teléfono (opcional)',
                      ),
                      validator: validatePhoneNumber,
                    ),
                    const SizedBox(height: 20),
                    TextFormField(
                      controller: address,
                      decoration: const InputDecoration(labelText: 'Dirección'),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () {
                if (formKey.currentState!.validate()) {
                  Navigator.pop(dialogContext, true);
                }
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
  );
  if (confirmed == true && context.mounted) {
    try {
      await store.updateResource(
        'empresas/mi-empresa',
        body: {
          'nombre': name.text.trim(),
          if (legalName.text.trim().isNotEmpty)
            'razonSocial': legalName.text.trim(),
          'correo': email.text.trim(),
          if (phone.text.trim().isNotEmpty) 'telefono': phone.text.trim(),
          if (address.text.trim().isNotEmpty) 'direccion': address.text.trim(),
        },
      );
      if (context.mounted) {
        if (store.dataError == null) {
          mostrarExito(context, 'Datos guardados con éxito.');
        } else {
          mostrarAlertaError(context, 'Los datos se guardaron, pero no se pudieron sincronizar con el servidor.');
        }
      }
    } on ApiException catch (error) {
      if (context.mounted) {
        mostrarAlertaError(context, error.message);
      }
    }
  }
  name.dispose();
  legalName.dispose();
  email.dispose();
  phone.dispose();
  address.dispose();
}

class _ProfileModule extends StatelessWidget {
  const _ProfileModule();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final role = store.role;
    final user = store.currentUser;
    final roleName = switch (role) {
      UserRole.admin => 'Administrador',
      UserRole.capturista => 'Capturista',
      UserRole.contador => 'Contador',
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        HeroCard(
          eyebrow: roleName,
          value: user.name,
          subtitle: '${user.email} · ${user.phone}',
        ),
        const SizedBox(height: 20),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const IconBox(Icons.manage_accounts_rounded),
                title: const Text('Datos personales'),
                subtitle: Text(
                  store.isAuthenticated && role != UserRole.admin
                      ? 'Solo un administrador puede actualizar el perfil'
                      : 'Nombre, correo y teléfono',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap:
                    !store.isAuthenticated || role == UserRole.admin
                        ? () => _editProfile(context, store, user)
                        : null,
              ),
              ListTile(
                leading: const IconBox(Icons.password_rounded),
                title: const Text('Cambiar contraseña'),
                subtitle: const Text('Actualiza tu contraseña de acceso'),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => _changePassword(context),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

Future<void> _editProfile(
  BuildContext context,
  AppStore store,
  AppUser user,
) async {
  final name = TextEditingController(text: user.name);
  final email = TextEditingController(text: user.email);
  final phone = TextEditingController(text: normalizePhoneNumber(user.phone));
  final formKey = GlobalKey<FormState>();
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (sheetContext) {
          final bottomInset = math.max(
            MediaQuery.viewInsetsOf(sheetContext).bottom,
            MediaQuery.viewPaddingOf(sheetContext).bottom,
          );
          return SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 24),
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  autovalidateMode: AutovalidateMode.onUserInteraction,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Editar datos personales',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: name,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Nombre completo',
                          prefixIcon: Icon(Icons.person_rounded),
                        ),
                        validator: (value) {
                          final parts = (value ?? '').trim().split(
                            RegExp(r'\s+'),
                          );
                          return parts.length < 2 ||
                                  parts.first.length < 2 ||
                                  parts.skip(1).join(' ').length < 2
                              ? 'Escribe nombre y apellido.'
                              : null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: email,
                        enabled: !store.isAuthenticated,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Correo electrónico',
                          prefixIcon: Icon(Icons.alternate_email_rounded),
                        ),
                        validator:
                            (value) =>
                                store.isAuthenticated
                                    ? null
                                    : validateEmailAddress(
                                      value,
                                      required: true,
                                    ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: phone,
                        keyboardType: TextInputType.phone,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        maxLength: 10,
                        decoration: const InputDecoration(
                          labelText: 'Teléfono',
                          prefixIcon: Icon(Icons.phone_rounded),
                        ),
                        validator: validatePhoneNumber,
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(sheetContext),
                              child: const Text('Cancelar'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              onPressed: () async {
                                if (!formKey.currentState!.validate()) {
                                  mostrarAlertaError(context, 'Revisa los campos marcados en rojo antes de guardar.');
                                  return;
                                }
                                final nameParts = name.text.trim().split(
                                  RegExp(r'\s+'),
                                );
                                try {
                                  if (store.isAuthenticated) {
                                    final userId = int.tryParse(user.id ?? '');
                                    if (userId == null) {
                                      throw const ApiException(
                                        'No se pudo identificar al usuario actual.',
                                      );
                                    }
                                    await store.updateResource(
                                      'usuarios/$userId',
                                      body: {
                                        'nombre': nameParts.first,
                                        'apellido':
                                            nameParts.skip(1).join(' '),
                                        if (phone.text.trim() !=
                                            normalizePhoneNumber(user.phone))
                                          'telefono': phone.text.trim(),
                                      },
                                    );
                                  }
                                  store.updateCurrentUser(
                                    name: name.text.trim(),
                                    email:
                                        store.isAuthenticated
                                            ? user.email
                                            : email.text.trim(),
                                    phone: phone.text.trim(),
                                  );
                                  if (!sheetContext.mounted) return;
                                  Navigator.pop(sheetContext);
                                  if (context.mounted &&
                                      store.isAuthenticated) {
                                        if (store.dataError == null) {
                                          mostrarExito(context, 'Datos guardados con éxito.');
                                        } else {
                                          mostrarAlertaError(context, 'Los datos se guardaron, pero no se pudieron sincronizar con el servidor.');
                                        }
                                  }
                                } on ApiException catch (error) {
                                  if (sheetContext.mounted) {
                                      mostrarAlertaError(context, error.message);
                                  }
                                }
                              },
                              icon: const Icon(Icons.save_rounded),
                              label: const Text('Guardar cambios'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
  );
  name.dispose();
  email.dispose();
  phone.dispose();
}

Future<void> _changePassword(BuildContext context) async {
  final current = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  final store = context.read<AppStore>();
  final formKey = GlobalKey<FormState>();
  final apiClient = ApiClient();
  final pageContext = context;
  final isBackendSession = store.isAuthenticated;
  var isSaving = false;
  var showCurrentPassword = false;
  var showNewPassword = false;
  var showConfirmPassword = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder:
        (sheetContext) => StatefulBuilder(
          builder: (context, setModalState) {
            final bottomInset = math.max(
              MediaQuery.viewInsetsOf(sheetContext).bottom,
              MediaQuery.viewPaddingOf(sheetContext).bottom,
            );
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(20, 0, 20, bottomInset + 24),
                child: SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Cambiar contraseña',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Escribe tu contraseña actual y define tu nueva contraseña (mínimo 8 caracteres). Puedes tocar el icono del ojo para verificar lo que escribes.',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: current,
                          obscureText: !showCurrentPassword,
                          onChanged: (_) => setModalState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Contraseña actual',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            suffixIcon: IconButton(
                              tooltip:
                                  showCurrentPassword
                                      ? 'Ocultar contraseña actual'
                                      : 'Mostrar contraseña actual',
                              onPressed:
                                  () => setModalState(
                                    () =>
                                        showCurrentPassword =
                                            !showCurrentPassword,
                                  ),
                              icon: Icon(
                                showCurrentPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          validator:
                              (value) =>
                                  (value ?? '').isEmpty
                                      ? 'Escribe tu contraseña actual.'
                                      : null,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: password,
                          obscureText: !showNewPassword,
                          onChanged: (_) => setModalState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Nueva contraseña',
                            helperText: 'Mínimo 8 caracteres.',
                            prefixIcon: const Icon(Icons.password_rounded),
                            suffixIcon: IconButton(
                              tooltip:
                                  showNewPassword
                                      ? 'Ocultar nueva contraseña'
                                      : 'Mostrar nueva contraseña',
                              onPressed:
                                  () => setModalState(
                                    () => showNewPassword = !showNewPassword,
                                  ),
                              icon: Icon(
                                showNewPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          validator: (value) {
                            final text = value ?? '';
                            if (text.length < 8) {
                              return 'Usa al menos 8 caracteres.';
                            }
                            if (current.text.isNotEmpty &&
                                text == current.text) {
                              return 'La nueva contraseña debe ser distinta a la actual.';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: confirmation,
                          obscureText: !showConfirmPassword,
                          onChanged: (_) => setModalState(() {}),
                          decoration: InputDecoration(
                            labelText: 'Confirmar nueva contraseña',
                            prefixIcon: const Icon(
                              Icons.verified_user_outlined,
                            ),
                            suffixIcon: IconButton(
                              tooltip:
                                  showConfirmPassword
                                      ? 'Ocultar confirmación'
                                      : 'Mostrar confirmación',
                              onPressed:
                                  () => setModalState(
                                    () =>
                                        showConfirmPassword =
                                            !showConfirmPassword,
                                  ),
                              icon: Icon(
                                showConfirmPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if ((value ?? '').isEmpty) {
                              return 'Repite la nueva contraseña para confirmarla.';
                            }
                            return value != password.text
                                ? 'Las contraseñas no coinciden.'
                                : null;
                          },
                        ),
                        const SizedBox(height: 24),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed:
                                    isSaving
                                        ? null
                                        : () => Navigator.pop(sheetContext),
                                child: const Text('Cancelar'),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: FilledButton.icon(
                                onPressed:
                                    isSaving
                                        ? null
                                        : () async {
                                          if (!formKey.currentState!
                                              .validate()) {
                                              mostrarAlertaError(context, 'Completa todos los campos de contraseña correctamente.');
                                            return;
                                          }
                                          final confirmed = await showDialog<
                                            bool
                                          >(
                                            context: sheetContext,
                                            builder:
                                                (dialogContext) => AlertDialog(
                                                  title: const Text(
                                                    '¿Confirmar cambio de contraseña?',
                                                  ),
                                                  content: const Text(
                                                    'Tu contraseña se actualizará de inmediato. Por seguridad, tu sesión actual se cerrará para que ingreses con tu nueva contraseña.',
                                                  ),
                                                  actions: [
                                                    TextButton(
                                                      onPressed:
                                                          () => Navigator.pop(
                                                            dialogContext,
                                                            false,
                                                          ),
                                                      child: const Text(
                                                        'Cancelar',
                                                      ),
                                                    ),
                                                    FilledButton(
                                                      onPressed:
                                                          () => Navigator.pop(
                                                            dialogContext,
                                                            true,
                                                          ),
                                                      child: const Text(
                                                        'Sí, cambiar contraseña',
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                          );
                                          if (confirmed != true ||
                                              !sheetContext.mounted) {
                                            return;
                                          }
                                          setModalState(() => isSaving = true);
                                          try {
                                            if (isBackendSession) {
                                              await apiClient.dio.patch<void>(
                                                'auth/contrasena/cambiar',
                                                data: {
                                                  'contrasenaActual':
                                                      current.text,
                                                  'nuevaContrasena':
                                                      password.text,
                                                },
                                              );
                                              await apiClient.tokenStorage
                                                  .clearTokens();
                                              await store.signOut();
                                            }
                                            if (!sheetContext.mounted) return;
                                            Navigator.pop(sheetContext);
                                            if (pageContext.mounted) {
                                              if (isBackendSession) {
                                                pageContext.go('/login');
                                              }
                                                mostrarExito(context, isBackendSession ? 'Contraseña actualizada. Inicia sesión con tu nueva contraseña.' : 'Contraseña actualizada correctamente.');
                                            }
                                          } on DioException catch (error) {
                                            if (sheetContext.mounted) {
                                                mostrarAlertaError(context, ApiException.fromDio( error, ).message);
                                            }
                                          } on ApiException catch (error) {
                                            if (sheetContext.mounted) {
                                                mostrarAlertaError(context, error.message);
                                            }
                                          } finally {
                                            if (sheetContext.mounted) {
                                              setModalState(
                                                () => isSaving = false,
                                              );
                                            }
                                          }
                                        },
                                icon:
                                    isSaving
                                        ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                        : const Icon(
                                          Icons.check_circle_outline_rounded,
                                        ),
                                label: Text(
                                  isSaving
                                      ? 'Actualizando…'
                                      : 'Confirmar cambio',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed:
                              isSaving
                                  ? null
                                  : () {
                                    Navigator.pop(sheetContext);
                                    pageContext.push(
                                      '/recuperar-contrasena',
                                      extra: store.currentUser.email,
                                    );
                                  },
                          child: const Text(
                            '¿Prefieres cambiarla con un código OTP al correo?',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
  );
  current.dispose();
  password.dispose();
  confirmation.dispose();
}

class _HelpModule extends StatelessWidget {
  const _HelpModule();

  @override
  Widget build(BuildContext context) {
    final role = context.watch<AppStore>().role;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        const InfoBanner(
          title: '¿Cómo podemos ayudarte?',
          text: 'Consulta respuestas y guías adaptadas a tu rol.',
          tone: AppColors.green,
          icon: Icons.help_rounded,
        ),
        const SizedBox(height: 20),
        const SectionTitle('Preguntas frecuentes'),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              for (final item in const [
                (
                  '¿Cómo se calcula la rentabilidad?',
                  'El reporte compara los ingresos de venta con los costos registrados en el ciclo. Al guardar nuevos movimientos, sincroniza la pantalla o vuelve a abrir el reporte para ver los indicadores actualizados.',
                ),
                (
                  '¿Por qué la merma puede no descontar kilos?',
                  'La merma se valida con la unidad de peso, su etapa y, cuando aplica, la cosecha de origen. Revisa que el registro esté ligado al ciclo y a la cosecha correctos; la API rechazará cambios que rompan el balance de masa.',
                ),
                (
                  '¿Cómo registro un cobro?',
                  'Abre Ventas, selecciona una venta y toca “Registrar cobro”. Captura fecha, monto y método de pago. El saldo pendiente y el estado se recalculan automáticamente.',
                ),
                (
                  '¿Puedo editar o eliminar una captura?',
                  'Puedes editar movimientos propios desde la bitácora cuando el servidor lo permite (por autoría, ventana de edición y estado del ciclo). La baja de movimientos y la eliminación de archivos requieren permisos de administrador.',
                ),
                (
                  '¿Cómo consulto archivos y exportaciones?',
                  'Usa el menú de acciones del registro o de la venta para agregar, consultar y descargar archivos. En Reportes selecciona PDF, XLSX o CSV y toca la opción de exportación.',
                ),
              ])
                ExpansionTile(
                  title: Text(item.$1),
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      child: Text(item.$2),
                    ),
                  ],
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const SectionTitle('Accesos rápidos'),
        Card(
          child: Column(
            children: [
              if (role != UserRole.contador)
                ListTile(
                  leading: const Icon(Icons.add_circle_outline_rounded),
                  title: const Text('Capturar movimiento'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/capture'),
                ),
              if (role != UserRole.contador)
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: const Text('Abrir bitácora'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/records'),
                ),
              if (role != UserRole.capturista)
                ListTile(
                  leading: const Icon(Icons.point_of_sale_outlined),
                  title: const Text('Consultar ventas'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/sales'),
                ),
              if (role != UserRole.capturista)
                ListTile(
                  leading: const Icon(Icons.assessment_outlined),
                  title: const Text('Abrir reportes'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/reports'),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const InfoBanner(
          title: 'Contacto de soporte no configurado',
          text:
              'Esta versión incluye guías y reportes descargables. Para habilitar contacto directo hace falta configurar un correo o canal oficial de soporte.',
          tone: AppColors.blue,
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }
}
