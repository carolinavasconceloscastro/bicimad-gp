import 'package:flutter/material.dart';

import '../../app/theme.dart';

/// Fondo de las pantallas de bienvenida: brillo azul arriba que se funde con
/// el negro, como la portada de una playlist.
class BrandBackdrop extends StatelessWidget {
  const BrandBackdrop({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppPalette.backdropGradient),
      child: child,
    );
  }
}

/// Logo de la app en una baldosa blanca con halo de marca.
class BrandLogoTile extends StatelessWidget {
  const BrandLogoTile({this.size = 92, this.imageKey, super.key});

  static const assetPath = 'assets/logo/bicimad_bikes_blue.png';

  final double size;
  final Key? imageKey;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: AppPalette.primary.withValues(alpha: 0.45),
            blurRadius: 42,
            spreadRadius: 2,
          ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(size * 0.13),
        child: SizedBox.square(
          dimension: size * 0.74,
          child: Image.asset(assetPath, key: imageKey, fit: BoxFit.contain),
        ),
      ),
    );
  }
}
