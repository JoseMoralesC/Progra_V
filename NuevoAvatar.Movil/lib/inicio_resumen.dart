import 'package:flutter/material.dart';

import 'mensajes.dart';
import 'prematricula.dart';
import 'sesion.dart';

class InicioResumen extends StatefulWidget {
  const InicioResumen(
      {super.key, required this.sesion, required this.abrirSeccion});

  final Sesion sesion;
  final void Function(int) abrirSeccion;

  @override
  State<InicioResumen> createState() => _InicioResumenState();
}

class _InicioResumenState extends State<InicioResumen> {
  int? _total;
  String? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    if (!mounted) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final registros = await widget.sesion.obtenerPrematriculas();
      if (mounted) setState(() => _total = registros.length);
    } on ErrorSesion catch (error) {
      if (mounted)
        setState(() {
          _total = null;
          _error = error.mensaje;
        });
    } catch (_) {
      if (mounted)
        setState(() {
          _total = null;
          _error = 'No se pudieron consultar las prematrículas.';
        });
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textoPrematricula = _cargando
        ? 'Consultando…'
        : _error != null
            ? 'No disponible'
            : '$_total registradas';
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Hola, ${widget.sesion.nombre}',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          const Text('Consulta el estado de tus gestiones.'),
          const SizedBox(height: 20),
          Text('Resumen', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          _Tarjeta(
              titulo: 'Prematrículas',
              detalle: textoPrematricula,
              icono: Icons.event_note_outlined),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error))),
          const _Tarjeta(
              titulo: 'Matrícula del periodo',
              detalle: 'Información no disponible',
              icono: Icons.assignment_outlined),
          const _Tarjeta(
              titulo: 'Cursos actuales',
              detalle: 'Información no disponible',
              icono: Icons.menu_book_outlined),
          const _Tarjeta(
              titulo: 'Facturas y pagos pendientes',
              detalle: 'Información no disponible',
              icono: Icons.receipt_long_outlined),
          const SizedBox(height: 18),
          Text('Accesos rápidos',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            OutlinedButton.icon(
                onPressed: () async {
                  final resultado = await Navigator.of(context).push<String>(
                    MaterialPageRoute(builder: (_) => PrematriculaPage(sesion: widget.sesion)),
                  );
                  if (resultado != null && context.mounted) {
                    mostrarMensaje(context, resultado);
                    await _cargar();
                  }
                },
                icon: const Icon(Icons.event_note_outlined),
                label: const Text('Prematrícula')),
            OutlinedButton.icon(
                onPressed: () => widget.abrirSeccion(2),
                icon: const Icon(Icons.assignment_outlined),
                label: const Text('Matrícula')),
            OutlinedButton.icon(
                onPressed: () => widget.abrirSeccion(1),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Mis cursos')),
            OutlinedButton.icon(
                onPressed: () => widget.abrirSeccion(3),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Pagos')),
          ]),
        ],
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta(
      {required this.titulo, required this.detalle, required this.icono});
  final String titulo;
  final String detalle;
  final IconData icono;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: Icon(icono, color: Theme.of(context).colorScheme.primary),
          title: Text(titulo),
          subtitle: Text(detalle),
        ),
      );
}
