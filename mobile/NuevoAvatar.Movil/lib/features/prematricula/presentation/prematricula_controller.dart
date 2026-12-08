import 'package:flutter/foundation.dart';

import '../../../core/sesion/sesion.dart';
import '../domain/opciones_prematricula.dart';
import '../domain/prematricula_repository.dart';

class PrematriculaController extends ChangeNotifier {
  PrematriculaController(this._crearRepositorio);

  final PrematriculaRepository Function() _crearRepositorio;
  PrematriculaRepository get _repositorio => _crearRepositorio();
  bool _activo = true;

  List<OpcionPrematricula> carreras = [];
  List<OpcionPrematricula> periodos = [];
  List<CursoPrematricula> cursos = [];
  Set<(int, int)> inscritos = {};
  int? carrera, periodo, curso;
  bool notificar = false, cargando = true, enviando = false;
  String? errorCarga, errorRegistro;

  void actualizar(VoidCallback cambio) {
    cambio();
    notifyListeners();
  }

  List<CursoPrematricula> get disponibles => [
        for (final opcion in cursos)
          if (periodo != null &&
              opcion.carrera == carrera &&
              !inscritos.contains((periodo, opcion.id)))
            opcion,
      ];

  Future<void> cargar() async {
    actualizar(() {
      cargando = true;
      errorCarga = null;
    });
    try {
      final (opciones, propias) = await (
        _repositorio.opciones(),
        _repositorio.propias(),
      ).wait;
      final datos = OpcionesPrematricula(opciones, propias);
      if (!_activo) return;
      actualizar(() {
        carreras = datos.carreras;
        periodos = datos.periodos;
        cursos = datos.cursos;
        inscritos = datos.inscritos;
        if (!carreras.any((o) => o.id == carrera)) carrera = null;
        if (!periodos.any((o) => o.id == periodo)) periodo = null;
        if (!disponibles.any((o) => o.id == curso)) curso = null;
      });
    } catch (_) {
      if (_activo) {
        actualizar(() => errorCarga =
            'No se pudieron consultar las opciones de prematrícula.');
      }
    } finally {
      if (_activo) actualizar(() => cargando = false);
    }
  }

  Future<({int id, bool correoEnviado})?> registrar({
    required int carrera,
    required int curso,
    required int periodo,
    required String observaciones,
    required bool notificar,
  }) async {
    actualizar(() {
      enviando = true;
      errorRegistro = null;
    });
    try {
      return await _repositorio.crear(
        carrera: carrera,
        curso: curso,
        periodo: periodo,
        observaciones: observaciones,
        notificar: notificar,
      );
    } on ErrorSesion catch (error) {
      if (_activo) actualizar(() => errorRegistro = error.mensaje);
      if (_activo) await cargar();
    } finally {
      if (_activo) actualizar(() => enviando = false);
    }
    return null;
  }

  @override
  void dispose() {
    _activo = false;
    super.dispose();
  }
}
