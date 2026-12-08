import 'package:flutter/material.dart';

class DestinoPendiente extends StatelessWidget {
  const DestinoPendiente({
    super.key,
    required this.titulo,
    required this.icono,
  });

  final String titulo;
  final IconData icono;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icono, size: 48, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(titulo, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'Esta sección aún no está disponible.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
