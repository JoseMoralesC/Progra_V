import 'package:flutter/material.dart';

import '../data/mis_cursos_api.dart';
import '../domain/modelos.dart';
import 'mis_cursos_controller.dart';

class MisCursosPage extends StatefulWidget {
  const MisCursosPage({super.key, required this.api, this.integrada = false});

  final MisCursosApi api;
  final bool integrada;

  @override
  State<MisCursosPage> createState() => _MisCursosPageState();
}

class _MisCursosPageState extends State<MisCursosPage> {
  late final MisCursosController _controlador;
  final _busqueda = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controlador = MisCursosController(widget.api);
    _controlador.addListener(_actualizar);
  }

  @override
  void didUpdateWidget(covariant MisCursosPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.api != widget.api) {
      _busqueda.clear();
      _controlador.cambiarRepositorio(widget.api);
    }
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizar);
    _controlador.dispose();
    _busqueda.dispose();
    super.dispose();
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final cuerpo = SafeArea(
      child: FutureBuilder<List<CursoMatriculado>>(
        key: ObjectKey(widget.api),
        future: _controlador.cursos,
        builder: (context, estado) {
          final cursos = estado.data ?? const <CursoMatriculado>[];
          final buscando = _normalizar(_busqueda.text);
          final visibles = cursos.where(
            (curso) => _normalizar(
              '${curso.nombre} ${curso.cursoId} ${curso.grupo} '
              '${curso.profesor ?? ''}',
            ).contains(buscando),
          );
          return RefreshIndicator(
            onRefresh: _controlador.recargar,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              children: [
                if (widget.integrada)
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Mis cursos',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Actualizar cursos',
                        onPressed: _controlador.recargar,
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                Text(
                  'Período actual',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                if (cursos.isNotEmpty)
                  TextField(
                    controller: _busqueda,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Buscar curso, grupo o profesor',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _busqueda.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Limpiar búsqueda',
                              onPressed: () => setState(_busqueda.clear),
                              icon: const Icon(Icons.close_rounded),
                            ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (estado.connectionState == ConnectionState.waiting)
                  const LinearProgressIndicator(
                    semanticsLabel: 'Cargando cursos',
                  ),
                if (estado.hasError)
                  _ErrorConsulta(error: estado.error!, reintentar: _controlador.recargar)
                else if (estado.hasData)
                  if (visibles.isEmpty)
                    _Mensaje(
                      icono: cursos.isEmpty
                          ? Icons.school_outlined
                          : Icons.search_off_rounded,
                      texto: cursos.isEmpty
                          ? 'No tienes cursos matriculados en el período actual.'
                          : 'No hay cursos que coincidan con la búsqueda.',
                    )
                  else
                    for (final curso in visibles)
                      Card(
                        key: ValueKey(curso.id),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 16,
                          ),
                          leading: const Icon(Icons.menu_book_rounded),
                          title: Text(curso.nombre),
                          subtitle: Text(
                            [
                              curso.grupo,
                              if (curso.profesor != null) curso.profesor!,
                            ].join(' · '),
                          ),
                          trailing: const Icon(Icons.chevron_right_rounded),
                          onTap: () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) =>
                                  _DetalleCurso(api: widget.api, curso: curso),
                            ),
                          ),
                        ),
                      ),
              ],
            ),
          );
        },
      ),
    );
    if (widget.integrada) return cuerpo;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis cursos'),
        actions: [
          IconButton(
            tooltip: 'Actualizar cursos',
            onPressed: _controlador.recargar,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: cuerpo,
    );
  }
}

class _DetalleCurso extends StatelessWidget {
  const _DetalleCurso({required this.api, required this.curso});

  final MisCursosApi api;
  final CursoMatriculado curso;

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final estilos = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Detalle del curso')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(curso.nombre, style: estilos.headlineSmall),
            const SizedBox(height: 16),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.groups_outlined),
                    title: const Text('Grupo'),
                    subtitle: Text(curso.grupo),
                  ),
                  ListTile(
                    leading: const Icon(Icons.person_outline_rounded),
                    title: const Text('Profesor'),
                    subtitle: Text(curso.profesor ?? 'No disponible'),
                  ),
                  ListTile(
                    leading: const Icon(Icons.schedule_rounded),
                    title: const Text('Horario'),
                    subtitle: Text(curso.horario ?? 'No disponible'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () => navigator.push<void>(
                MaterialPageRoute(
                  builder: (_) => _ConsultaCurso<NotaCurso>(
                    titulo: 'Notas',
                    curso: curso,
                    consultar: () => api.notas(curso),
                    sinResultados: 'Todavía no hay notas registradas.',
                    contenido: _resumenNotas,
                  ),
                ),
              ),
              icon: const Icon(Icons.fact_check_outlined),
              label: const Text('Ver notas'),
            ),
            OutlinedButton.icon(
              onPressed: () => navigator.push<void>(
                MaterialPageRoute(
                  builder: (_) => _ConsultaCurso<IntentoAcademico>(
                    titulo: 'Historial',
                    curso: curso,
                    consultar: () => api.historial(curso),
                    sinResultados:
                        'No hay intentos registrados para este curso.',
                    contenido: _resumenHistorial,
                  ),
                ),
              ),
              icon: const Icon(Icons.history_rounded),
              label: const Text('Ver historial'),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _resumenNotas(List<NotaCurso> notas) {
    final acumulado = notas.fold<num>(
      0,
      (total, nota) => total + nota.nota * nota.porcentaje / 100,
    );
    return [
      Card(
        child: ListTile(
          leading: const Icon(Icons.calculate_outlined),
          title: const Text('Acumulado'),
          trailing: Text(acumulado.toStringAsFixed(2)),
        ),
      ),
      const SizedBox(height: 8),
      for (final nota in notas)
        ListTile(
          title: Text(nota.rubro),
          subtitle: Text('${nota.porcentaje}% de la calificación'),
          trailing: Text(nota.nota.toStringAsFixed(2)),
        ),
    ];
  }

  List<Widget> _resumenHistorial(List<IntentoAcademico> intentos) => [
    for (final intento in intentos)
      Card(
        child: ListTile(
          title: Text(intento.periodo),
          subtitle: Text(
            intento.matriculaId == curso.id
                ? 'Matrícula seleccionada'
                : 'Matrícula anterior',
          ),
          trailing: Text(
            intento.promedio?.toStringAsFixed(2) ?? 'Sin promedio',
          ),
        ),
      ),
  ];
}

class _ConsultaCurso<T> extends StatefulWidget {
  const _ConsultaCurso({
    required this.titulo,
    required this.curso,
    required this.consultar,
    required this.sinResultados,
    required this.contenido,
  });

  final String titulo;
  final CursoMatriculado curso;
  final Future<List<T>> Function() consultar;
  final String sinResultados;
  final List<Widget> Function(List<T>) contenido;

  @override
  State<_ConsultaCurso<T>> createState() => _ConsultaCursoState<T>();
}

class _ConsultaCursoState<T> extends State<_ConsultaCurso<T>> {
  late Future<List<T>> _consulta;

  @override
  void initState() {
    super.initState();
    _consulta = widget.consultar();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.titulo)),
      body: SafeArea(
        child: FutureBuilder<List<T>>(
          future: _consulta,
          builder: (context, estado) => ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                widget.curso.nombre,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              if (estado.connectionState == ConnectionState.waiting)
                const LinearProgressIndicator(semanticsLabel: 'Consultando')
              else if (estado.hasError)
                _ErrorConsulta(
                  error: estado.error!,
                  reintentar: () {
                    final consulta = widget.consultar();
                    setState(() {
                      _consulta = consulta;
                    });
                  },
                )
              else if (estado.data case final datos? when datos.isNotEmpty)
                ...widget.contenido(datos)
              else
                _Mensaje(
                  icono: Icons.info_outline,
                  texto: widget.sinResultados,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ErrorConsulta extends StatelessWidget {
  const _ErrorConsulta({required this.error, required this.reintentar});

  final Object error;
  final VoidCallback reintentar;

  @override
  Widget build(BuildContext context) {
    final detalle = error;
    return Column(
      children: [
        _Mensaje(
          icono: Icons.error_outline_rounded,
          texto: detalle is MisCursosError
              ? detalle.mensaje
              : 'No pudimos consultar los datos. Intenta de nuevo.',
        ),
        OutlinedButton(onPressed: reintentar, child: const Text('Reintentar')),
      ],
    );
  }
}

class _Mensaje extends StatelessWidget {
  const _Mensaje({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 8),
      child: Column(
        children: [
          Icon(icono, size: 32, color: Theme.of(context).colorScheme.primary),
          const SizedBox(height: 8),
          Text(texto, textAlign: TextAlign.center),
        ],
      ),
    );
  }
}

String _normalizar(String texto) {
  const origen = 'áéíóúü';
  const destino = 'aeiouu';
  var limpio = texto.trim().toLowerCase();
  for (var i = 0; i < origen.length; i++) {
    limpio = limpio.replaceAll(origen[i], destino[i]);
  }
  return limpio;
}
