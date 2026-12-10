import 'package:flutter/material.dart';

import '../../../core/presentation/mensajes.dart';
import '../../../core/sesion/sesion.dart';
import '../data/sesion_prematricula_repository.dart';
import '../domain/opciones_prematricula.dart';
import 'prematricula_controller.dart';

class PrematriculaPage extends StatefulWidget {
  const PrematriculaPage({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PrematriculaPage> createState() => _PrematriculaPageState();
}

class _PrematriculaPageState extends State<PrematriculaPage> {
  final _observaciones = TextEditingController();
  late final PrematriculaController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = PrematriculaController(
        () => SesionPrematriculaRepository(widget.sesion));
    _controlador.addListener(_actualizar);
    _controlador.cargar();
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizar);
    _controlador.dispose();
    _observaciones.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    if (_controlador.enviando || _controlador.curso == null ||
        _controlador.periodo == null || _controlador.carrera == null) return;
    final curso = _controlador.disponibles.firstWhere((c) => c.id == _controlador.curso);
    final periodo = _controlador.periodos.firstWhere((p) => p.id == _controlador.periodo);
    final carrera = _controlador.carreras.firstWhere((c) => c.id == _controlador.carrera);
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Confirmar prematr\u00edcula',
      mensaje: '${carrera.nombre}\n${curso.nombre}\n${periodo.nombre}',
    );
    if (!confirmado || !mounted || _controlador.enviando) return;
    final resultado = await _controlador.registrar(
      carrera: carrera.id,
      curso: curso.id,
      periodo: periodo.id,
      observaciones: _observaciones.text,
      notificar: _controlador.notificar,
    );
    if (!mounted || resultado == null) return;
    final correo = !_controlador.notificar
        ? ''
        : resultado.correoEnviado
            ? ' Se envi\u00f3 la confirmaci\u00f3n a tu correo.'
            : ' No se pudo confirmar el env\u00edo del correo.';
    Navigator.pop(context, 'Prematr\u00edcula #${resultado.id} registrada.$correo');
  }

  Widget _selector(
    String nombre,
    int? valor,
    List<OpcionPrematricula> opciones,
    ValueChanged<int?> cambio,
  ) {
    return DropdownButtonFormField<int>(
      key: ValueKey((nombre, valor)),
      initialValue: valor,
      isExpanded: true,
      decoration: InputDecoration(labelText: nombre),
      items: [
        for (final opcion in opciones)
          DropdownMenuItem(value: opcion.id, child: Text(opcion.nombre)),
      ],
      onChanged: _controlador.enviando || opciones.isEmpty ? null : cambio,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cursos = _controlador.disponibles;
    return PopScope(
      canPop: !_controlador.enviando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Prematrícula')),
        body: SafeArea(
          child: _controlador.cargando
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (_controlador.errorRegistro != null)
                      Text(
                        _controlador.errorRegistro!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (_controlador.errorCarga != null) ...[
                      Text(_controlador.errorCarga!),
                      TextButton(
                        onPressed: _controlador.cargar,
                        child: const Text('Reintentar'),
                      ),
                    ] else if (_controlador.periodos.isEmpty)
                      const Text('No hay períodos futuros disponibles.')
                    else if (_controlador.carreras.isEmpty)
                      const Text('No hay carreras disponibles.')
                    else ...[
                      _selector(
                        'Carrera',
                        _controlador.carrera,
                        _controlador.carreras,
                        (id) => _controlador.actualizar(() {
                          _controlador.carrera = id;
                          _controlador.curso = null;
                        }),
                      ),
                      _selector(
                        'Período',
                        _controlador.periodo,
                        _controlador.periodos,
                        (id) => _controlador.actualizar(() {
                          _controlador.periodo = id;
                          _controlador.curso = null;
                        }),
                      ),
                      _selector('Curso', _controlador.curso, [
                        for (final c in cursos) (id: c.id, nombre: c.nombre),
                      ], (id) => _controlador.actualizar(() => _controlador.curso = id)),
                      if (_controlador.carrera != null &&
                          _controlador.periodo != null &&
                          cursos.isEmpty)
                        const Text(
                          'No hay cursos disponibles para esta carrera y período.',
                        ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _observaciones,
                        enabled: !_controlador.enviando,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Observaciones (opcional)',
                        ),
                      ),
                      CheckboxListTile(
                        value: _controlador.notificar,
                        onChanged: _controlador.enviando
                            ? null
                            : (v) => _controlador.actualizar(() => _controlador.notificar = v == true),
                        title: const Text('Recibir confirmación por correo'),
                      ),
                      FilledButton(
                        onPressed: _controlador.curso == null || _controlador.enviando
                            ? null
                            : _confirmar,
                        child: Text(
                          _controlador.enviando ? 'Registrando…' : 'Registrar prematrícula',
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
