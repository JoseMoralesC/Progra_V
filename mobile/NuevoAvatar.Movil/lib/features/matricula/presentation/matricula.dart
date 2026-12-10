import 'package:flutter/material.dart';

import '../../../core/presentation/mensajes.dart';
import '../data/matricula_api.dart';
import '../domain/matricula.dart';
import '../domain/matricula_repository.dart';
import '../../../core/sesion/sesion.dart';
import 'matricula_controller.dart';

class MatriculaPage extends StatefulWidget {
  const MatriculaPage({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<MatriculaPage> createState() => _MatriculaPageState();
}

class _MatriculaPageState extends State<MatriculaPage> {
  late final MatriculaRepository _api;
  late final MatriculaController _controlador;

  @override
  void initState() {
    super.initState();
    _api = MatriculaApi(widget.sesion);
    _controlador = MatriculaController(_api);
    _controlador.addListener(_actualizarControlador);
    _cargarOpciones();
    _cargarPropias();
  }

  void _actualizarControlador() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizarControlador);
    _controlador.dispose();
    super.dispose();
  }

  List<OpcionMatricula> get _gruposDelCurso => _controlador.opciones
      .where((opcion) => opcion.cursoId == _controlador.cursoId)
      .toList();

  Map<int, String> get _cursos {
    final cursos = <int, String>{};
    for (final opcion in _controlador.opciones) {
      cursos.putIfAbsent(opcion.cursoId, () => opcion.cursoNombre);
    }
    return cursos;
  }

  Future<bool> _cargarOpciones() => _controlador.cargarOpciones();

  Future<bool> _cargarPropias() => _controlador.cargarPropias();

  Future<void> _recargarTodo() async {
    await Future.wait([_cargarOpciones(), _cargarPropias()]);
  }

  Future<void> _confirmarMatricula() async {
    final opcion = _controlador.grupo;
    if (_controlador.enviando || _controlador.cargandoPropias || _controlador.resultado != null || _controlador.opcionInciertaSeleccionada != null || opcion == null) {
      return;
    }
    if (_controlador.matriculaActivaSeleccionada || _controlador.conflictoSeleccionado != null) {
      setState(() {});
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

    await _controlador.registrar(opcion);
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
    for (final opcion in _controlador.opciones) {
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
                  if (_controlador.cargandoOpciones)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Cargando cursos disponibles',
                    )
                  else if (_controlador.errorOpciones != null)
                    _ErrorCarga(
                      mensaje: _error(_controlador.errorOpciones!),
                      reintentar: _cargarOpciones,
                    )
                  else if (_controlador.opciones.isEmpty)
                    const _EstadoVacio(
                      mensaje:
                          'No hay cursos y grupos disponibles para matrícula en períodos activos.',
                    )
                  else ...[
                    DropdownButtonFormField<int>(
                      value: _controlador.cursoId,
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
                      onChanged: _controlador.enviando || _controlador.resultado != null
                          ? null
                          : (id) => setState(() {
                                _controlador.cursoId = id;
                                _controlador.grupo = null;
                                _controlador.mensajeResultado = null;
                              }),
                    ),
                    if (_controlador.cursoId != null) ...[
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
                              groupValue: _controlador.grupo?.grupoId,
                              onChanged: _controlador.enviando || _controlador.resultado != null
                                  ? null
                                  : (_) => setState(() {
                                        _controlador.grupo = opcion;
                                        _controlador.mensajeResultado = null;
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
                    if (_controlador.grupo != null) ...[
                      const SizedBox(height: 8),
                      _ResumenGrupo(opcion: _controlador.grupo!, fecha: _fecha),
                    ],
                    if (_controlador.grupo != null && _controlador.matriculaActivaSeleccionada) ...[
                      const SizedBox(height: 10),
                      Text(
                        'Ya tienes una matrícula activa para este curso, grupo y período. Selecciona otra combinación.',
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ] else if (_controlador.conflictoSeleccionado != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _controlador.conflictoSeleccionado == 'duplicidad'
                            ? 'Ya existe una matrícula activa para esta combinación.'
                            : _controlador.conflictoSeleccionado == 'cupo'
                                ? 'El grupo alcanzó su cupo máximo. Selecciona otro grupo.'
                                : 'Esta combinación quedó bloqueada porque no se pudo identificar la causa del conflicto.',
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      ),
                    ],
                    if (_controlador.mensajeResultado != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _controlador.mensajeResultado!,
                          style: TextStyle(
                            color: _controlador.resultado != null
                                ? Theme.of(context).colorScheme.primary
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ],
                    if (_controlador.opcionInciertaSeleccionada != null) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _controlador.cargandoPropias
                            ? null
                            : () => _controlador.resolverEnvioIncierto(_controlador.opcionInciertaSeleccionada!),
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Consultar mis matrículas'),
                      ),
                    ],
                    if (_controlador.resultado != null) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: () => _abrirDetalle(
                              _controlador.resultado!,
                              opcion: _controlador.opcionResultado,
                              verificada: _controlador.resultadoVerificado,
                            ),
                            icon: const Icon(Icons.open_in_new_rounded),
                            label: const Text('Ver detalle'),
                          ),
                          if (!_controlador.resultadoVerificado)
                            OutlinedButton.icon(
                              onPressed: _controlador.cargandoPropias
                                  ? null
                                  : _controlador.verificarPersistencia,
                              icon: const Icon(Icons.refresh_rounded),
                              label: const Text('Actualizar detalle'),
                            ),
                          if (_controlador.resultadoVerificado)
                            OutlinedButton(
                              onPressed: _controlador.nuevaMatricula,
                              child: const Text('Nueva matrícula'),
                            ),
                        ],
                      ),
                    ] else ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _controlador.grupo == null ||
                                  _controlador.enviando ||
                                  _controlador.cargandoPropias ||
                                  _controlador.opcionInciertaSeleccionada != null ||
                                  _controlador.errorOpciones != null ||
                                  _controlador.matriculaActivaSeleccionada ||
                                  _controlador.conflictoSeleccionado != null
                              ? null
                              : _confirmarMatricula,
                          icon: _controlador.enviando
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check_circle_outline),
                          label: Text(_controlador.enviando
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
                        onPressed: _controlador.cargandoPropias ? null : _cargarPropias,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                  if (_controlador.cargandoPropias)
                    const LinearProgressIndicator(
                      semanticsLabel: 'Consultando matrículas propias',
                    )
                  else if (_controlador.errorPropias != null)
                    _ErrorCarga(
                      mensaje: _error(_controlador.errorPropias!),
                      reintentar: _cargarPropias,
                    )
                  else if (_controlador.matriculas.isEmpty)
                    const _EstadoVacio(
                      mensaje: 'Todavía no tienes matrículas registradas.',
                    )
                  else
                    for (final matricula in _controlador.matriculas)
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
