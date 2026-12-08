import 'package:flutter/foundation.dart';

import '../domain/mis_cursos_repository.dart';
import '../domain/modelos.dart';

class MisCursosController extends ChangeNotifier {
  MisCursosController(this._repositorio) {
    cursos = _repositorio.cursosActuales();
  }

  MisCursosRepository _repositorio;
  late Future<List<CursoMatriculado>> cursos;

  void cambiarRepositorio(MisCursosRepository repositorio) {
    _repositorio = repositorio;
    cursos = _repositorio.cursosActuales();
  }

  Future<void> recargar() async {
    final consulta = _repositorio.cursosActuales();
    cursos = consulta;
    notifyListeners();
    try {
      await consulta;
    } catch (_) {
      // FutureBuilder presenta el error y deja disponible el reintento.
    }
  }
}
