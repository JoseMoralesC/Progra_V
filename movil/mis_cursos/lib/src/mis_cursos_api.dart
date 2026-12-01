import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// La aplicación anfitriona obtiene y renueva la sesión al hacer el GET.
class MisCursosApi {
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

class MisCursosError implements Exception {
  const MisCursosError(this.mensaje);

  final String mensaje;
}

class CursoMatriculado {
  const CursoMatriculado({
    required this.id,
    required this.cursoId,
    required this.grupoId,
    required this.periodoId,
    required this.nombre,
    this.numeroGrupo,
    this.profesor,
    this.horario,
  });

  factory CursoMatriculado.fromJson(Map<String, dynamic> json) {
    final cursoId = json['cursoId'] as int;
    return CursoMatriculado(
      id: json['id'] as int,
      cursoId: cursoId,
      grupoId: json['grupoId'] as int,
      periodoId: json['periodoId'] as int,
      nombre: texto(json['cursoNombre']) ?? 'Curso $cursoId',
      numeroGrupo: json['numeroGrupo'] as int?,
      profesor: texto(json['profesorNombre']),
      horario: texto(json['horario']),
    );
  }

  final int id;
  final int cursoId;
  final int grupoId;
  final int periodoId;
  final String nombre;
  final int? numeroGrupo;
  final String? profesor;
  final String? horario;

  String get grupo => 'Grupo ${numeroGrupo ?? grupoId}';
}

class NotaCurso {
  const NotaCurso({
    required this.matriculaId,
    required this.rubro,
    required this.nota,
    required this.porcentaje,
  });

  factory NotaCurso.fromJson(Map<String, dynamic> json) => NotaCurso(
    matriculaId: json['matriculaId'] as int,
    rubro: texto(json['rubro']) ?? 'Rubro',
    nota: json['nota'] as num,
    porcentaje: json['porcentaje'] as num,
  );

  final int matriculaId;
  final String rubro;
  final num nota;
  final num porcentaje;
}

class IntentoAcademico {
  const IntentoAcademico({
    required this.matriculaId,
    required this.cursoId,
    required this.periodoId,
    this.anio,
    this.numeroPeriodo,
    this.promedio,
  });

  factory IntentoAcademico.fromJson(Map<String, dynamic> json) =>
      IntentoAcademico(
        matriculaId: json['matriculaId'] as int,
        cursoId: json['codigoCurso'] as int,
        periodoId: json['periodoId'] as int,
        anio: json['anio'] as int?,
        numeroPeriodo: json['numeroPeriodo'] as int?,
        promedio: json['promedio'] as num?,
      );

  final int matriculaId;
  final int cursoId;
  final int periodoId;
  final int? anio;
  final int? numeroPeriodo;
  final num? promedio;

  String get periodo => anio == null || numeroPeriodo == null
      ? 'Período $periodoId'
      : 'Período $numeroPeriodo de $anio';
}

String? texto(Object? dato) {
  if (dato is! String || dato.trim().isEmpty) return null;
  return dato.trim();
}
