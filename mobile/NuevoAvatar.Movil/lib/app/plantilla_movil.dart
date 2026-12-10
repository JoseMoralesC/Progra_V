import 'package:flutter/material.dart';
import 'package:nuevo_avatar_mis_cursos/mis_cursos.dart';

import '../core/presentation/destino_pendiente.dart';
import '../core/presentation/mensajes.dart';
import '../features/inicio/presentation/inicio_resumen.dart';
import '../features/expediente/presentation/expediente.dart';
import '../features/matricula/presentation/matricula.dart';
import '../features/pagos/presentation/pagos.dart';
import '../core/sesion/sesion.dart';

class PlantillaMovil extends StatefulWidget {
  const PlantillaMovil({super.key, required this.sesion});

  final Sesion sesion;

  @override
  State<PlantillaMovil> createState() => _PlantillaMovilState();
}

class _PlantillaMovilState extends State<PlantillaMovil> {
  int _seleccion = 0;
  late MisCursosApi _misCursos;

  @override
  void initState() {
    super.initState();
    _conectarCursos();
  }

  @override
  void didUpdateWidget(covariant PlantillaMovil oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sesion != widget.sesion) _conectarCursos();
  }

  void _conectarCursos() {
    _misCursos = MisCursosApi(
      gateway: widget.sesion.gateway,
      getAutorizado: widget.sesion.consultarAcademico,
    );
  }

  static const _destinos = <DestinoMovil>[
    DestinoMovil('Inicio', Icons.home_outlined, Icons.home),
    DestinoMovil('Mis cursos', Icons.menu_book_outlined, Icons.menu_book),
    DestinoMovil('Matrícula', Icons.assignment_outlined, Icons.assignment),
    DestinoMovil('Pagos', Icons.receipt_long_outlined, Icons.receipt_long),
    DestinoMovil('Perfil', Icons.person_outline, Icons.person),
  ];

  @override
  Widget build(BuildContext context) {
    final destino = _destinos[_seleccion];
    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            tooltip: 'Cerrar sesi\u00f3n',
            icon: const Icon(Icons.logout),
            onPressed: () async {
              final confirmar = await confirmarAccion(
                context,
                titulo: 'Cerrar sesi\u00f3n',
                mensaje: '\u00bfDeseas cerrar la sesi\u00f3n?',
              );
              if (confirmar) await widget.sesion.salir();
            },
          ),
        ],
        titleSpacing: 16,
        title: Row(
          children: [
            Image.asset('assets/nuevo-avatar-logo.png', height: 36),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Nuevo Avatar'),
                  Text(destino.titulo,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: switch (_seleccion) {
          0 => InicioResumen(
            sesion: widget.sesion,
            abrirSeccion: (indice) => setState(() => _seleccion = indice),
          ),
          1 => MisCursosPage(api: _misCursos, integrada: true),
          2 => MatriculaPage(sesion: widget.sesion),
          3 => PagosPage(sesion: widget.sesion),
          4 => Expediente(sesion: widget.sesion),
          _ => DestinoPendiente(titulo: destino.titulo, icono: destino.icono),
        },
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _seleccion,
        onDestinationSelected: (indice) => setState(() => _seleccion = indice),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          for (final item in _destinos)
            NavigationDestination(
              icon: Icon(item.icono),
              selectedIcon: Icon(item.iconoSeleccionado),
              label: item.titulo,
            ),
        ],
      ),
    );
  }
}

class DestinoMovil {
  const DestinoMovil(this.titulo, this.icono, this.iconoSeleccionado);

  final String titulo;
  final IconData icono;
  final IconData iconoSeleccionado;
}
