import 'package:flutter/material.dart';

import 'mensajes.dart';
import 'matricula_api.dart';
import 'sesion.dart';

class MatriculaPage extends StatefulWidget {
  const MatriculaPage({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<MatriculaPage> createState() => _MatriculaPageState();
}

class _MatriculaPageState extends State<MatriculaPage> {
  late final MatriculaApi _api;
  List<OpcionMatricula> _opciones = const [];
  List<MatriculaPropia> _matriculas = const [];
  bool _cargandoOpciones = true;
  bool _cargandoPropias = true;
  bool _enviando = false;
  Object? _errorOpciones;
  Object? _errorPropias;
  int? _cursoId;
  OpcionMatricula? _grupo;
  MatriculaPropia? _resultado;
  OpcionMatricula? _opcionResultado;
  bool _resultadoVerificado = false;
  bool _postIncierto = false;
  String? _mensajeResultado;
  int _versionOpciones = 0;
  int _versionPropias = 0;

  @override
  void initState() {
    super.initState();
    _api = MatriculaApi(widget.sesion);
    _cargarOpciones();
    _cargarPropias();
  }

  List<OpcionMatricula> get _gruposDelCurso => _opciones
      .where((opcion) => opcion.cursoId == _cursoId)
      .toList();

  Map<int, String> get _cursos {
    final cursos = <int, String>{};
    for (final opcion in _opciones) {
      cursos.putIfAbsent(opcion.cursoId, () => opcion.cursoNombre);
    }
    return cursos;
  }

  Future<bool> _cargarOpciones() async {
    final version = ++_versionOpciones;
    if (mounted) {
      setState(() {
        _cargandoOpciones = true;
        _errorOpciones = null;
      });
    }
    try {
      final opciones = await _api.opciones();
      if (!mounted || version != _versionOpciones) return false;
      setState(() {
        _opciones = opciones;
        if (_cursoId != null && !opciones.any((o) => o.cursoId == _cursoId)) {
          _cursoId = null;
          _grupo = null;
        } else if (_grupo != null &&
            !opciones.any(
              (o) => o.grupoId == _grupo!.grupoId && o.cursoId == _cursoId,
            )) {
          _grupo = null;
        }
      });
      return true;
    } catch (error) {
      if (mounted && version == _versionOpciones) {
        setState(() => _errorOpciones = error);
      }
      return false;
    } finally {
      if (mounted && version == _versionOpciones) {
        setState(() => _cargandoOpciones = false);
      }
    }
  }

  Future<bool> _cargarPropias() async {
    final version = ++_versionPropias;
    if (mounted) {
      setState(() {
        _cargandoPropias = true;
        _errorPropias = null;
      });
    }
    try {
      final matriculas = await _api.propias();
      if (!mounted || version != _versionPropias) return false;
      setState(() => _matriculas = matriculas);
      return true;
    } catch (error) {
      if (mounted && version == _versionPropias) {
        setState(() => _errorPropias = error);
      }
      return false;
    } finally {
      if (mounted && version == _versionPropias) {
        setState(() => _cargandoPropias = false);
      }
    }
  }

  Future<void> _recargarTodo() async {
    await Future.wait([_cargarOpciones(), _cargarPropias()]);
  }

  Future<void> _confirmarMatricula() async {
    final opcion = _grupo;
    if (_enviando || _resultado != null || _postIncierto || opcion == null) {
      return;
    }
    final continuar = await confirmarAccion(
      context,
      titulo: 'Confirmar matrícula',
      mensaje:
          '¿Deseas matricularte en ${opcion.cursoNombre}, grupo ${opcion.numeroGrupo} (${opcion.periodo})?',
      textoConfirmar: 'Confirmar matrícula',
    );
    if (!continuar || !mounted) return;

    setState(() {
      _enviando = true;
      _mensajeResultado = null;
    });
    try {
      final creada = await _api.crear(
        cursoId: opcion.cursoId,
        grupoId: opcion.grupoId,
      );
      if (!mounted) return;
      setState(() {
        _resultado = creada;
        _opcionResultado = opcion;
        _resultadoVerificado = false;
        _postIncierto = false;
        _mensajeResultado =
            'El servidor confirmó la creación. Consultando el registro persistido…';
      });
      await _verificarPersistencia();
    } on ResultadoMatriculaIncierto {
      if (!mounted) return;
      setState(() {
        _resultado = null;
        _opcionResultado = opcion;
        _resultadoVerificado = false;
        _postIncierto = true;
        _mensajeResultado =
            'No recibimos respuesta del servidor. Consultaremos tus matrículas antes de permitir otro envío.';
      });
      await _resolverEnvioIncierto(opcion);
    } on ErrorSesion catch (error) {
      if (mounted) setState(() => _mensajeResultado = error.mensaje);
    } on MatriculaApiError catch (error) {
      if (mounted) {
        setState(() => _mensajeResultado = error.mensaje);
        if (error.statusCode == 409) await _cargarPropias();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _mensajeResultado =
            'No se pudo completar la matrícula. Revisa tus matrículas antes de volver a intentarlo.');
      }
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _verificarPersistencia() async {
    final consultaCorrecta = await _cargarPropias();
    if (!mounted) return;
    if (!consultaCorrecta) {
      setState(() => _mensajeResultado =
          'El servidor confirmó la creación, pero no pudimos consultar el registro persistido. Actualiza la consulta; no es necesario repetir el envío.');
      return;
    }
    final resultado = _resultado;
    final opcion = _opcionResultado;
    if (resultado == null || opcion == null) return;
    final encontrado = _buscarRegistro(resultado, opcion);
    if (encontrado == null) {
      setState(() => _mensajeResultado =
          'El servidor confirmó la creación, pero la consulta propia aún no devuelve el registro. Puedes actualizar la consulta sin volver a enviarlo.');
      return;
    }
    setState(() {
      _resultado = encontrado;
      _resultadoVerificado = true;
      _mensajeResultado = 'Matrícula creada y encontrada en tus registros.';
    });
  }

  Future<void> _resolverEnvioIncierto(OpcionMatricula opcion) async {
    final consultaCorrecta = await _cargarPropias();
    if (!mounted) return;
    if (!consultaCorrecta) {
      setState(() => _mensajeResultado =
          'No pudimos determinar el resultado. Actualiza “Mis matrículas” antes de intentar de nuevo.');
      return;
    }
    MatriculaPropia? encontrado;
    for (final registro in _matriculas) {
      if (registro.cursoId == opcion.cursoId &&
          registro.grupoId == opcion.grupoId &&
          registro.periodoId == opcion.periodoId) {
        encontrado = registro;
        break;
      }
    }
    if (encontrado != null) {
      setState(() {
        _resultado = encontrado;
        _resultadoVerificado = true;
        _postIncierto = false;
        _mensajeResultado =
            'Encontramos una matrícula propia para esa selección. Revisa el detalle antes de realizar otra operación.';
      });
      return;
    }
    setState(() {
      _postIncierto = false;
      _mensajeResultado =
          'La consulta no encontró una matrícula para esa selección. Ya puedes revisar y confirmar manualmente si deseas volver a intentarlo.';
    });
  }

  MatriculaPropia? _buscarRegistro(
    MatriculaPropia respuestaPost,
    OpcionMatricula opcion,
  ) {
    for (final registro in _matriculas) {
      if (registro.id == respuestaPost.id) return registro;
    }
    for (final registro in _matriculas) {
      if (registro.cursoId == opcion.cursoId &&
          registro.grupoId == opcion.grupoId &&
          registro.periodoId == opcion.periodoId) {
        return registro;
      }
    }
    return null;
  }

  void _nuevaMatricula() {
    setState(() {
      _cursoId = null;
      _grupo = null;
      _resultado = null;
      _opcionResultado = null;
      _resultadoVerificado = false;
      _postIncierto = false;
      _mensajeResultado = null;
    });
  }

  void _abrirDetalle(
    MatriculaPropia registro, {
    OpcionMatricula? opcion,
    required bool verificada,
  }) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => DetalleMatriculaPage(
          matricula: registro,
          opcion: opcion ?? _opcionPara(registro),
          verificada: verificada,
        ),
      ),
    );
  }

  OpcionMatricula? _opcionPara(MatriculaPropia registro) {
    for (final opcion in _opciones) {
      if (opcion.cursoId == registro.cursoId &&
          opcion.grupoId == registro.grupoId &&
          opcion.periodoId == registro.periodoId) {
        return opcion;
      }
    }
    return null;
  }

  String _error(Object error) {
    if (error is ErrorSesion) return error.mensaje;
    if (error is MatriculaApiError) return error.mensaje;
    if (error is FormatException) {
      return 'El servicio devolvió información que no pudimos interpretar.';
    }
    return 'No se pudo consultar el servicio. Inténtalo nuevamente.';
  }

  String _fecha(DateTime fecha) => fecha.toLocal().toIso8601String().split('T').first;

  @override
  Widget build(BuildContext context) {
    final cursos = _cursos;
    final grupos = _gruposDelCurso
      ..sort((a, b) => a.numeroGrupo.compareTo(b.numeroGrupo));

    return RefreshIndicator(
      onRefresh: _recargarTodo,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Matrícula',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ),
              IconButton(
                tooltip: 'Actualizar opciones y matrículas',
                onPressed: _recargarTodo,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          const Text('Elige un curso y un grupo de período activo.'),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Registrar matrícula',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  if (_cargandoOpciones)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Cargando cursos disponibles',
                    )
                  else if (_errorOpciones != null)
                    _ErrorCarga(
                      mensaje: _error(_errorOpciones!),
                      reintentar: _cargarOpciones,
                    )
                  else if (_opciones.isEmpty)
                    const _EstadoVacio(
                      mensaje:
                          'No hay cursos y grupos disponibles para matrícula en períodos activos.',
                    )
                  else ...[
                    DropdownButtonFormField<int>(
                      value: _cursoId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Curso',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final entrada in cursos.entries)
                          DropdownMenuItem<int>(
                            value: entrada.key,
                            child: Text(
                              entrada.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: _enviando || _resultado != null
                          ? null
                          : (id) => setState(() {
                                _cursoId = id;
                                _grupo = null;
                                _mensajeResultado = null;
                              }),
                    ),
                    if (_cursoId != null) ...[
                      const SizedBox(height: 16),
                      Text('Grupo',
                          style: Theme.of(context).textTheme.titleMedium),
                      if (grupos.isEmpty)
                        const _EstadoVacio(
                          mensaje: 'Este curso no tiene grupos elegibles.',
                        )
                      else
                        for (final opcion in grupos)
                          Card(
                            child: RadioListTile<int>(
                              value: opcion.grupoId,
                              groupValue: _grupo?.grupoId,
                              onChanged: _enviando || _resultado != null
                                  ? null
                                  : (_) => setState(() {
                                        _grupo = opcion;
                                        _mensajeResultado = null;
                                      }),
                              title: Text('Grupo ${opcion.numeroGrupo}'),
                              subtitle: Text(
                                '${opcion.profesorNombre}\n${opcion.horario}\n'
                                '${opcion.periodo} · ${_fecha(opcion.fechaInicio)} – ${_fecha(opcion.fechaFin)}',
                              ),
                              isThreeLine: true,
                            ),
                          ),
                    ],
                    if (_grupo != null) ...[
                      const SizedBox(height: 8),
                      _ResumenGrupo(opcion: _grupo!, fecha: _fecha),
                    ],
                    if (_mensajeResultado != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _mensajeResultado!,
                          style: TextStyle(
                            color: _resultado != null
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    if (_postIncierto) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _cargandoPropias
                            ? null
                            : () => _resolverEnvioIncierto(_opcionResultado!),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Consultar mis matrículas'),
                      ),
                    ],
                    if (_resultado != null) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _abrirDetalle(
                              _resultado!,
                              opcion: _opcionResultado,
                              verificada: _resultadoVerificado,
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Ver detalle'),
                          ),
                          if (!_resultadoVerificado)
                            OutlinedButton.icon(
                              onPressed: _cargandoPropias
                                  ? null
                                  : _verificarPersistencia,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Actualizar detalle'),
                            ),
                          if (_resultadoVerificado)
                            OutlinedButton(
                              onPressed: _nuevaMatricula,
                              child: const Text('Nueva matrícula'),
                            ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _grupo == null ||
                                  _enviando ||
                                  _postIncierto ||
                                  _errorOpciones != null
                              ? null
                              : _confirmarMatricula,
                          icon: _enviando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(_enviando
                              ? 'Registrando matrícula…'
                              : 'Continuar y confirmar'),
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Mis matrículas',
                            style: Theme.of(context).textTheme.titleLarge),
                      ),
                      IconButton(
                        tooltip: 'Actualizar mis matrículas',
                        onPressed: _cargandoPropias ? null : _cargarPropias,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  if (_cargandoPropias)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Consultando matrículas propias',
                    )
                  else if (_errorPropias != null)
                    _ErrorCarga(
                      mensaje: _error(_errorPropias!),
                      reintentar: _cargarPropias,
                    )
                  else if (_matriculas.isEmpty)
                    const _EstadoVacio(
                      mensaje: 'Todavía no tienes matrículas registradas.',
                    )
                  else
                    for (final matricula in _matriculas)
                      Card(
                        child: ListTile(
                          onTap: () => _abrirDetalle(
                            matricula,
                            verificada: true,
                          ),
                          leading: const Icon(Icons.assignment_outlined),
                          title: Text(matricula.cursoNombre ??
                              'Curso ${matricula.cursoId}'),
                          subtitle: Text(
                            'Grupo ${matricula.numeroGrupo ?? matricula.grupoId} · '
                            'Período ${matricula.periodoId} · ${matricula.estado}',
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class DetalleMatriculaPage extends StatelessWidget {
  const DetalleMatriculaPage({
    super.key,
    required this.matricula,
    required this.opcion,
    required this.verificada,
  });

  final MatriculaPropia matricula;
  final OpcionMatricula? opcion;
  final bool verificada;

  @override
  Widget build(BuildContext context) {
    final periodo = opcion?.periodo ?? 'Período ${matricula.periodoId}';
    final fecha = matricula.fechaMatricula?.toLocal().toIso8601String().split('T').first;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle de matrícula')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.assignment_turned_in_outlined),
                  title: Text(matricula.cursoNombre ??
                      opcion?.cursoNombre ??
                      'Curso ${matricula.cursoId}'),
                  subtitle: Text('Matrícula #${matricula.id} · ${matricula.estado}'),
                ),
                const Divider(height: 1),
                _DatoDetalle(
                  etiqueta: 'Grupo',
                  valor: 'Grupo ${matricula.numeroGrupo ?? opcion?.numeroGrupo ?? matricula.grupoId}',
                ),
                _DatoDetalle(etiqueta: 'Período', valor: periodo),
                if (opcion != null) ...[
                  _DatoDetalle(etiqueta: 'Profesor', valor: opcion!.profesorNombre),
                  _DatoDetalle(etiqueta: 'Horario', valor: opcion!.horario),
                  _DatoDetalle(
                    etiqueta: 'Fechas del período',
                    valor: '${opcion!.fechaInicio.toLocal().toIso8601String().split('T').first} – '
                        '${opcion!.fechaFin.toLocal().toIso8601String().split('T').first}',
                  ),
                  _DatoDetalle(
                    etiqueta: 'Capacidad máxima del grupo',
                    valor: opcion!.cupo.toString(),
                  ),
                ] else ...[
                  _DatoDetalle(
                    etiqueta: 'Profesor',
                    valor: matricula.profesorNombre ?? 'No disponible en la respuesta',
                  ),
                  _DatoDetalle(
                    etiqueta: 'Horario',
                    valor: matricula.horario ?? 'No disponible en la respuesta',
                  ),
                ],
                if (fecha != null)
                  _DatoDetalle(etiqueta: 'Fecha de matrícula', valor: fecha),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              verificada
                  ? 'Registro consultado desde tus matrículas persistidas.'
                  : 'El servidor confirmó la solicitud, pero este detalle aún no se ha verificado con la consulta de matrículas propias.',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _ResumenGrupo extends StatelessWidget {
  const _ResumenGrupo({required this.opcion, required this.fecha});

  final OpcionMatricula opcion;
  final String Function(DateTime) fecha;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Resumen de selección',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              Text('Curso: ${opcion.cursoNombre}'),
              Text('Grupo: ${opcion.numeroGrupo}'),
              Text('Profesor: ${opcion.profesorNombre}'),
              Text('Horario: ${opcion.horario}'),
              Text('Período: ${opcion.periodo}'),
              Text('Fechas: ${fecha(opcion.fechaInicio)} – ${fecha(opcion.fechaFin)}'),
              Text('Capacidad máxima del grupo: ${opcion.cupo}'),
            ],
          ),
        ),
      );
}

class _DatoDetalle extends StatelessWidget {
  const _DatoDetalle({required this.etiqueta, required this.valor});

  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) => ListTile(
        title: Text(etiqueta),
        subtitle: Text(valor),
        dense: true,
      );
}

class _ErrorCarga extends StatelessWidget {
  const _ErrorCarga({required this.mensaje, required this.reintentar});

  final String mensaje;
  final Future<bool> Function() reintentar;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(mensaje, style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton.icon(
            onPressed: reintentar,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Reintentar'),
          ),
        ],
      );
}

class _EstadoVacio extends StatelessWidget {
  const _EstadoVacio({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 4),
        child: Text(mensaje, textAlign: TextAlign.center),
      );
}
