import 'package:flutter/material.dart';
import 'package:nuevo_avatar_mis_cursos/mis_cursos.dart';

import '../../../core/presentation/mensajes.dart';
import '../../prematricula/presentation/prematricula.dart';
import '../../prematricula/data/sesion_prematricula_repository.dart';
import '../../pagos/data/sesion_finanzas_repository.dart';
import '../../../core/sesion/sesion.dart';

class InicioResumen extends StatefulWidget {
  const InicioResumen({
    super.key,
    required this.sesion,
    required this.abrirSeccion,
  });

  final Sesion sesion;
  final void Function(int) abrirSeccion;

  @override
  State<InicioResumen> createState() => _InicioResumenState();
}

class _InicioResumenState extends State<InicioResumen> {
  int? _total;
  String? _error;
  int? _matriculasActuales;
  int? _cursosActuales;
  String? _errorAcademico;
  int? _facturasPendientes;
  String? _errorFinanciero;
  bool _cargando = true;
  bool _cargandoAcademico = true;
  bool _cargandoFinanciero = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  Future<void> _cargar() async {
    await Future.wait([
      _cargarPrematriculas(),
      _cargarAcademico(),
      _cargarFinanciero(),
    ]);
  }

  Future<void> _cargarPrematriculas() async {
    if (!mounted) return;
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final registros = await SesionPrematriculaRepository(widget.sesion).propias();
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

  Future<void> _cargarAcademico() async {
    if (!mounted) return;
    setState(() {
      _cargandoAcademico = true;
      _errorAcademico = null;
    });
    try {
      final api = MisCursosApi(
        gateway: widget.sesion.gateway,
        getAutorizado: widget.sesion.consultarAcademico,
      );
      final cursos = await api.cursosActuales();
      if (mounted) {
        setState(() {
          _matriculasActuales = cursos.length;
          _cursosActuales = cursos.map((curso) => curso.cursoId).toSet().length;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _matriculasActuales = null;
          _cursosActuales = null;
          _errorAcademico = 'No se pudo consultar la información académica.';
        });
      }
    } finally {
      if (mounted) setState(() => _cargandoAcademico = false);
    }
  }

  Future<void> _cargarFinanciero() async {
    if (!mounted) return;
    setState(() {
      _cargandoFinanciero = true;
      _errorFinanciero = null;
    });
    try {
      final total = (await SesionFinanzasRepository(widget.sesion)
              .facturas(pendientes: true))
          .length;
      if (mounted) setState(() => _facturasPendientes = total);
    } catch (_) {
      if (mounted) {
        setState(() {
          _facturasPendientes = null;
          _errorFinanciero = 'No se pudieron consultar las facturas.';
        });
      }
    } finally {
      if (mounted) setState(() => _cargandoFinanciero = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textoPrematricula = _cargando
        ? 'Consultando…'
        : _error != null
        ? 'No disponible'
        : '$_total registradas';
    final textoMatricula = _cargandoAcademico
        ? 'Consultando…'
        : _errorAcademico != null
        ? 'No disponible'
        : '$_matriculasActuales activas en el periodo';
    final textoCursos = _cargandoAcademico
        ? 'Consultando…'
        : _errorAcademico != null
        ? 'No disponible'
        : '$_cursosActuales cursos en el periodo';
    final textoFinanciero = _cargandoFinanciero
        ? 'Consultando…'
        : _errorFinanciero != null
        ? 'No disponible'
        : '$_facturasPendientes facturas pendientes';
    return RefreshIndicator(
      onRefresh: _cargar,
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Hola, ${widget.sesion.nombre}',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          const Text('Consulta el estado de tus gestiones.'),
          const SizedBox(height: 20),
          Text('Resumen', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          _Tarjeta(
            titulo: 'Prematrículas',
            detalle: textoPrematricula,
            icono: Icons.event_note_outlined,
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          _Tarjeta(
            titulo: 'Matrícula del periodo',
            detalle: textoMatricula,
            icono: Icons.assignment_outlined,
          ),
          _Tarjeta(
            titulo: 'Cursos actuales',
            detalle: textoCursos,
            icono: Icons.menu_book_outlined,
          ),
          if (_errorAcademico != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                _errorAcademico!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          _Tarjeta(
            titulo: 'Facturas y pagos pendientes',
            detalle: textoFinanciero,
            icono: Icons.receipt_long_outlined,
          ),
          if (_errorFinanciero != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                _errorFinanciero!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 18),
          Text(
            'Accesos rápidos',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () async {
                  final resultado = await Navigator.of(context).push<String>(
                    MaterialPageRoute(
                      builder: (_) => PrematriculaPage(sesion: widget.sesion),
                    ),
                  );
                  if (resultado != null && context.mounted) {
                    mostrarMensaje(context, resultado);
                    await _cargar();
                  }
                },
                icon: const Icon(Icons.event_note_outlined),
                label: const Text('Prematrícula'),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.abrirSeccion(2),
                icon: const Icon(Icons.assignment_outlined),
                label: const Text('Matrícula'),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.abrirSeccion(1),
                icon: const Icon(Icons.menu_book_outlined),
                label: const Text('Mis cursos'),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.abrirSeccion(3),
                icon: const Icon(Icons.receipt_long_outlined),
                label: const Text('Pagos'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Tarjeta extends StatelessWidget {
  const _Tarjeta({
    required this.titulo,
    required this.detalle,
    required this.icono,
  });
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
