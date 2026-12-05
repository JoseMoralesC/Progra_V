import 'package:flutter/material.dart';

import 'mensajes.dart';
import 'sesion.dart';

class PrematriculaPage extends StatefulWidget {
  const PrematriculaPage({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PrematriculaPage> createState() => _PrematriculaPageState();
}

typedef _Opcion = ({int id, String nombre});
typedef _Curso = ({int id, String nombre, int carrera});

class _PrematriculaPageState extends State<PrematriculaPage> {
  final _observaciones = TextEditingController();
  List<_Opcion> _carreras = [];
  List<_Opcion> _periodos = [];
  List<_Curso> _cursos = [];
  Set<(int, int)> _inscritos = {};
  int? _carrera;
  int? _periodo;
  int? _curso;
  bool _notificar = false;
  bool _cargando = true;
  bool _enviando = false;
  String? _errorCarga;
  String? _errorRegistro;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _observaciones.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _errorCarga = null;
    });
    try {
      final (opciones, propias) = await (
        widget.sesion.opcionesPrematricula(),
        widget.sesion.obtenerPrematriculas(),
      ).wait;
      final carreras = <_Opcion>[
        for (final fila in opciones['carreras'] as List)
          (id: fila['id'] as int, nombre: fila['nombre'] as String),
      ];
      final periodos = <_Opcion>[
        for (final fila in opciones['periodos'] as List)
          (
            id: fila['id'] as int,
            nombre: "Período ${fila['id']} · ${fila['fechaInicio']}",
          ),
      ];
      final cursos = <_Curso>[
        for (final fila in opciones['cursos'] as List)
          (
            id: fila['id'] as int,
            nombre: fila['nombre'] as String,
            carrera: fila['carreraId'] as int,
          ),
      ];
      final inscritos = <(int, int)>{
        for (final fila in propias)
          for (final id in fila['cursos'] as List)
            (fila['periodoId'] as int, id as int),
      };
      if (!mounted) return;
      setState(() {
        _carreras = carreras;
        _periodos = periodos;
        _cursos = cursos;
        _inscritos = inscritos;
        if (!carreras.any((o) => o.id == _carrera)) _carrera = null;
        if (!periodos.any((o) => o.id == _periodo)) _periodo = null;
        if (!_disponibles.any((o) => o.id == _curso)) _curso = null;
      });
    } catch (_) {
      if (mounted)
        setState(
          () => _errorCarga =
              'No se pudieron consultar las opciones de prematrícula.',
        );
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  List<_Curso> get _disponibles => [
    for (final curso in _cursos)
      if (_periodo != null &&
          curso.carrera == _carrera &&
          !_inscritos.contains((_periodo, curso.id)))
        curso,
  ];

  Future<void> _confirmar() async {
    if (_enviando || _curso == null || _periodo == null || _carrera == null)
      return;
    final curso = _disponibles.firstWhere((c) => c.id == _curso);
    final periodo = _periodos.firstWhere((p) => p.id == _periodo);
    final carrera = _carreras.firstWhere((c) => c.id == _carrera);
    final confirmado = await confirmarAccion(
      context,
      titulo: 'Confirmar prematrícula',
      mensaje: '${carrera.nombre}\n${curso.nombre}\n${periodo.nombre}',
    );
    if (!confirmado || !mounted || _enviando) return;
    setState(() {
      _enviando = true;
      _errorRegistro = null;
    });
    try {
      final resultado = await widget.sesion.crearPrematricula(
        carrera: carrera.id,
        curso: curso.id,
        periodo: periodo.id,
        observaciones: _observaciones.text,
        notificar: _notificar,
      );
      final correo = !_notificar
          ? ''
          : resultado.correoEnviado
          ? ' Se envió la confirmación a tu correo.'
          : ' No se pudo confirmar el envío del correo.';
      if (mounted)
        Navigator.pop(
          context,
          'Prematrícula #${resultado.id} registrada.$correo',
        );
    } on ErrorSesion catch (e) {
      if (mounted) setState(() => _errorRegistro = e.mensaje);
      if (mounted) await _cargar();
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Widget _selector(
    String nombre,
    int? valor,
    List<_Opcion> opciones,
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
      onChanged: _enviando || opciones.isEmpty ? null : cambio,
    );
  }

  @override
  Widget build(BuildContext context) {
    final cursos = _disponibles;
    return PopScope(
      canPop: !_enviando,
      child: Scaffold(
        appBar: AppBar(title: const Text('Prematrícula')),
        body: SafeArea(
          child: _cargando
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    if (_errorRegistro != null)
                      Text(
                        _errorRegistro!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (_errorCarga != null) ...[
                      Text(_errorCarga!),
                      TextButton(
                        onPressed: _cargar,
                        child: const Text('Reintentar'),
                      ),
                    ] else if (_periodos.isEmpty)
                      const Text('No hay períodos futuros disponibles.')
                    else if (_carreras.isEmpty)
                      const Text('No hay carreras disponibles.')
                    else ...[
                      _selector(
                        'Carrera',
                        _carrera,
                        _carreras,
                        (id) => setState(() {
                          _carrera = id;
                          _curso = null;
                        }),
                      ),
                      _selector(
                        'Período',
                        _periodo,
                        _periodos,
                        (id) => setState(() {
                          _periodo = id;
                          _curso = null;
                        }),
                      ),
                      _selector('Curso', _curso, [
                        for (final c in cursos) (id: c.id, nombre: c.nombre),
                      ], (id) => setState(() => _curso = id)),
                      if (_carrera != null &&
                          _periodo != null &&
                          cursos.isEmpty)
                        const Text(
                          'No hay cursos disponibles para esta carrera y período.',
                        ),
                      const SizedBox(height: 16),
                      TextField(
                        controller: _observaciones,
                        enabled: !_enviando,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Observaciones (opcional)',
                        ),
                      ),
                      CheckboxListTile(
                        value: _notificar,
                        onChanged: _enviando
                            ? null
                            : (v) => setState(() => _notificar = v == true),
                        title: const Text('Recibir confirmación por correo'),
                      ),
                      FilledButton(
                        onPressed: _curso == null || _enviando
                            ? null
                            : _confirmar,
                        child: Text(
                          _enviando ? 'Registrando…' : 'Registrar prematrícula',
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
