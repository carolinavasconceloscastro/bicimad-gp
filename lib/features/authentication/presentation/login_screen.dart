import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/config/app_identity.dart';
import '../../../shared/widgets/brand_backdrop.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/riding_cyclist_strip.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  var _didApplyRememberedEmail = false;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final rememberedEmail = authState.rememberedEmail;
    if (!_didApplyRememberedEmail &&
        _emailController.text.isEmpty &&
        rememberedEmail != null &&
        rememberedEmail.isNotEmpty) {
      _emailController.text = rememberedEmail;
      _didApplyRememberedEmail = true;
    }
    final textTheme = Theme.of(context).textTheme;

    Widget step(int index, Widget child) => EntranceFadeSlide(
      delay: Duration(milliseconds: 90 * index),
      child: child,
    );

    return Scaffold(
      body: BrandBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const EntranceFadeSlide(
                        scaleFrom: 0.8,
                        offset: Offset.zero,
                        duration: Duration(milliseconds: 650),
                        child: _LoginLogo(),
                      ),
                      const SizedBox(height: 22),
                      step(
                        1,
                        Text(
                          appDisplayName,
                          textAlign: TextAlign.center,
                          style: textTheme.displaySmall,
                        ),
                      ),
                      const SizedBox(height: 6),
                      step(
                        2,
                        Text(
                          'Tus viajes en BiciMAD, en modo carrera.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyLarge?.copyWith(
                            color: AppPalette.textMuted,
                          ),
                        ),
                      ),
                      const RidingCyclistStrip(
                        height: 48,
                        delay: Duration(milliseconds: 250),
                      ),
                      const SizedBox(height: 18),
                      step(
                        3,
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Expanded(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  'Introduce tu usuario y contraseña de BiciMAD',
                                  maxLines: 1,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(
                                      context,
                                    ).colorScheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              key: const ValueKey('login_credentials_info'),
                              onPressed: _showCredentialsInfo,
                              tooltip: 'Información sobre tus credenciales',
                              visualDensity: VisualDensity.compact,
                              constraints: const BoxConstraints.tightFor(
                                width: 32,
                                height: 32,
                              ),
                              padding: EdgeInsets.zero,
                              icon: const Icon(Icons.info_outline, size: 21),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      step(
                        4,
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            labelText: 'Email',
                            prefixIcon: Icon(Icons.mail_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.trim().isEmpty) {
                              return 'Introduce tu email.';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                      step(
                        5,
                        TextFormField(
                          controller: _passwordController,
                          obscureText: true,
                          decoration: const InputDecoration(
                            labelText: 'Contraseña',
                            prefixIcon: Icon(Icons.lock_outline),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Introduce tu contraseña.';
                            }
                            return null;
                          },
                          onFieldSubmitted: (_) => _submit(),
                        ),
                      ),
                      if (authState.errorMessage != null) ...[
                        const SizedBox(height: 16),
                        Text(
                          authState.errorMessage!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 24),
                      step(
                        6,
                        FilledButton.icon(
                          onPressed: authState.isLoading ? null : _submit,
                          icon: authState.isLoading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.login),
                          label: const Text('Entrar con MPass'),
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final email = _emailController.text.trim();
    final password = _passwordController.text;
    await ref
        .read(authControllerProvider.notifier)
        .login(email: email, password: password);
    if (mounted) {
      _passwordController.clear();
    }
  }

  Future<void> _showCredentialsInfo() async {
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Uso de tus credenciales'),
        content: const Text(
          'Tu contraseña se utiliza únicamente para iniciar sesión en MPass '
          'y acceder a la información de tus viajes de BiciMAD. No se '
          'almacena en el dispositivo ni en la nube.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }
}

class _LoginLogo extends StatelessWidget {
  const _LoginLogo();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: BrandLogoTile(size: 96, imageKey: ValueKey('login_bikes_logo')),
    );
  }
}
