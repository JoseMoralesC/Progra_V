import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/modelos.dart';
import '../domain/mis_cursos_repository.dart';

/// La aplicación anfitriona obtiene y renueva la sesión al hacer el GET.
class MisCursosApi implements MisCursosRepository {
  MisCursosApi({required Uri gateway, required this.getAutorizado})
    : _gateway = gateway;

  final Uri _gateway;
  final Future<http.Response> Function(Uri uri) getAutorizado;

  Future<List<CursoMatriculado>> cursosActuales() async {
    final filas = await _consultar('/gateway/mat/matricula/propia', {
      'periodoActual': 'true',
    });
    return filas.map(CursoMatriculado.fromJson).toList(growable: false);
  }

  Future<List<NotaCurso>> notas(CursoMatriculado curso) async {
    final filas = await _consultar('/gateway/mat/obtenernotas/propias', {
      'cursoId': curso.cursoId.toString(),
      'grupoId': curso.grupoId.toString(),
    });
    return filas
        .map(NotaCurso.fromJson)
        .where((nota) => nota.matriculaId == curso.id)
        .toList(growable: false);
  }

  Future<List<IntentoAcademico>> historial(CursoMatriculado curso) async {
    final filas = await _consultar('/gateway/mat/historialacademico/propio');
    final intentos = filas
        .map(IntentoAcademico.fromJson)
        .where((intento) => intento.cursoId == curso.cursoId)
        .toList();
    intentos.sort((a, b) {
      final porAnio = (b.anio ?? 0).compareTo(a.anio ?? 0);
      if (porAnio != 0) return porAnio;
      final porPeriodo = (b.numeroPeriodo ?? b.periodoId).compareTo(
        a.numeroPeriodo ?? a.periodoId,
      );
      return porPeriodo != 0
          ? porPeriodo
          : b.matriculaId.compareTo(a.matriculaId);
    });
    return intentos;
  }

  Future<List<Map<String, dynamic>>> _consultar(
    String ruta, [
    Map<String, String>? query,
  ]) async {
    final uri = _gateway.replace(path: ruta, queryParameters: query);
    final res = await getAutorizado(uri).timeout(const Duration(seconds: 35));
    if (res.statusCode == 401 || res.statusCode == 403) {
      throw const MisCursosError('La sesión no permite consultar estos datos.');
    }
    if (res.statusCode != 200) {
      throw const MisCursosError('El servicio académico no está disponible.');
    }
    final contenido = jsonDecode(utf8.decode(res.bodyBytes));
    if (contenido is! List || contenido.any((fila) => fila is! Map)) {
      throw const FormatException('Respuesta académica inválida');
    }
    return contenido.cast<Map<String, dynamic>>();
  }
}

