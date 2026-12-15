import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/config/app_identity.dart';
import '../../../shared/widgets/brand_backdrop.dart';
import '../../../shared/widgets/motion.dart';
import '../../../shared/widgets/riding_cyclist_strip.dart';
import '../../social/presentation/social_auth_gate.dart';
import '../../trips/domain/trip_history_sync.dart';

class AuthGate extends ConsumerWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);

    return switch (authState.gateStatus) {
      AuthGateStatus.initializing => _InitializingSessionView(
        progress: authState.syncProgress,
      ),
      AuthGateStatus.sessionRecoveryError => const _SessionRecoveryErrorView(),
      AuthGateStatus.authenticated => const SocialAuthGate(),
      AuthGateStatus.unauthenticated => const _InitializingSessionView(),
    };
  }
}

class _InitializingSessionView extends StatelessWidget {
  const _InitializingSessionView({this.progress});

  final TripHistorySyncProgress? progress;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      body: BrandBackdrop(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const EntranceFadeSlide(
                    scaleFrom: 0.72,
                    offset: Offset.zero,
                    duration: Duration(milliseconds: 700),
                    child: BrandLogoTile(size: 104),
                  ),
                  const SizedBox(height: 26),
                  EntranceFadeSlide(
                    delay: const Duration(milliseconds: 160),
                    child: Text(appDisplayName, style: textTheme.headlineLarge),
                  ),
                  const SizedBox(height: 28),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24),
                    child: RidingCyclistStrip(loop: true, height: 56),
                  ),
                  const SizedBox(height: 18),
                  EntranceFadeSlide(
                    delay: const Duration(milliseconds: 320),
                    child: Text(
                      progress != null
                          ? 'Recuperando viajes...'
                          : 'Preparando la aplicación…',
                      style: textTheme.bodyMedium?.copyWith(
                        color: AppPalette.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const SizedBox(
                    width: 120,
                    child: ClipRRect(
                      borderRadius: BorderRadius.all(Radius.circular(99)),
                      child: LinearProgressIndicator(minHeight: 3),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SessionRecoveryErrorView extends ConsumerWidget {
  const _SessionRecoveryErrorView();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authControllerProvider);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.cloud_off_outlined,
                    size: 54,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'No se ha podido recuperar tu sesión',
                    textAlign: TextAlign.center,
                    style: textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    authState.errorMessage ??
                        'Revisa la conexión y vuelve a intentarlo.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => ref
                        .read(authControllerProvider.notifier)
                        .retrySessionRecovery(),
                    icon: const Icon(Icons.refresh),
                    label: const Text('Reintentar'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                    icon: const Icon(Icons.logout),
                    label: const Text('Cerrar sesión'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
