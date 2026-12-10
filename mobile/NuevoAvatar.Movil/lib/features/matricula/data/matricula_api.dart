import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/sesion/sesion.dart';
import '../domain/matricula.dart';
import '../domain/matricula_repository.dart';

/// Cliente móvil de las operaciones de matrícula propia, mediante Sesion.
class MatriculaApi implements MatriculaRepository {
  MatriculaApi(this._sesion);

  final Sesion _sesion;

  @override
  Future<List<OpcionMatricula>> opciones() async {
    final respuesta = await _sesion.enviarConSesion('/gateway/mat/matricula/propia/opciones');
    final contenido = _validar(respuesta, esperado: 200);
    if (contenido is! List || contenido.any((fila) => fila is! Map)) {
      throw const FormatException('La respuesta de opciones no es válida.');
    }
    return contenido
        .cast<Map>()
        .map((fila) => OpcionMatricula.desdeJson(
              fila.map((clave, valor) => MapEntry(clave.toString(), valor)),
            ))
        .toList(growable: false);
  }

  @override
  Future<List<MatriculaPropia>> propias() async {
    final respuesta = await _sesion.enviarConSesion('/gateway/mat/matricula/propia');
    final contenido = _validar(respuesta, esperado: 200);
    if (contenido is! List || contenido.any((fila) => fila is! Map)) {
      throw const FormatException(
        'La respuesta de matrículas propias no es válida.',
      );
    }
    return contenido
        .cast<Map>()
        .map((fila) => MatriculaPropia.desdeJson(
              fila.map((clave, valor) => MapEntry(clave.toString(), valor)),
            ))
        .toList(growable: false);
  }

  @override
  Future<MatriculaPropia> crear({
    required int cursoId,
    required int grupoId,
  }) async {
    if (cursoId <= 0 || grupoId <= 0) {
      throw ArgumentError('Los identificadores seleccionados no son válidos.');
    }
    late final http.Response respuesta;
    try {
      respuesta = await _sesion.enviarConSesion(
        '/gateway/mat/matricula/propia',
        crear: true,
        resultadoIncierto: true,
        cambios: {'cursoId': cursoId, 'grupoId': grupoId},
      );
    } on ResultadoEnvioIncierto {
      throw const ResultadoMatriculaIncierto();
    }
    final contenido = _validar(respuesta, esperado: 201);
    if (contenido is! Map) {
      throw const FormatException('La respuesta de matrícula no es válida.');
    }
    return MatriculaPropia.desdeJson(
      contenido.map((clave, valor) => MapEntry(clave.toString(), valor)),
    );
  }

  dynamic _validar(http.Response respuesta, {required int esperado}) {
    if (respuesta.statusCode != esperado) {
      throw MatriculaApiError(
        respuesta.statusCode,
        _mensajeError(respuesta),
      );
    }
    try {
      return jsonDecode(utf8.decode(respuesta.bodyBytes));
    } on FormatException {
      throw const FormatException('El servicio devolvió datos inválidos.');
    }
  }

  String _mensajeError(http.Response respuesta) {
    switch (respuesta.statusCode) {
      case 400:
        return _detalle(respuesta) ??
            'La solicitud no es válida. Revisa la selección.';
      case 401:
        return 'La sesión venció. Inicia sesión nuevamente.';
      case 403:
        return _detalle(respuesta) ?? 'No tienes permiso para esta operación.';
      case 404:
        return _detalle(respuesta) ??
            'El curso, grupo o período seleccionado ya no existe.';
      case 409:
        return _detalle(respuesta) ??
            'La matrícula ya existe o el grupo alcanzó su capacidad máxima.';
      case 422:
        return _detalle(respuesta) ??
            'El grupo o período ya no cumple las reglas de matrícula.';
      case 502:
        return 'El servicio de Matrícula no está disponible.';
      case 503:
        return 'Autenticación o una dependencia no está disponible.';
      default:
        if (respuesta.statusCode >= 500) {
          return 'Ocurrió un error del servidor. Inténtalo más tarde.';
        }
        return _detalle(respuesta) ??
            'No se pudo completar la operación (HTTP ${respuesta.statusCode}).';
    }
  }

  String? _detalle(http.Response respuesta) {
    try {
      final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
      if (datos is Map) {
        for (final clave in ['detail', 'error', 'mensaje', 'message', 'title']) {
          final valor = datos[clave];
          if (valor is String && valor.trim().isNotEmpty) return valor.trim();
        }
      }
    } on FormatException {
      // Se utiliza el mensaje correspondiente al código HTTP.
    }
    return null;
  }
}

class MatriculaApiError implements Exception {
  const MatriculaApiError(this.statusCode, this.mensaje);

  final int statusCode;
  final String mensaje;

  @override
  String toString() => mensaje;
}

