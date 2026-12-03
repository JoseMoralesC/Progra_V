import 'dart:convert';

import 'package:http/http.dart' as http;

import 'sesion.dart';

/// Cliente móvil de las operaciones de matrícula propia, mediante Sesion.
class MatriculaApi {
  MatriculaApi(this._sesion);

  final Sesion _sesion;

  Future<List<OpcionMatricula>> opciones() async {
    final respuesta = await _sesion.consultarOpcionesMatricula();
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

  Future<List<MatriculaPropia>> propias() async {
    final respuesta = await _sesion.consultarMatriculasPropias();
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

  Future<MatriculaPropia> crear({
    required int cursoId,
    required int grupoId,
  }) async {
    final respuesta = await _sesion.registrarMatriculaPropia(
      cursoId: cursoId,
      grupoId: grupoId,
    );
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

class OpcionMatricula {
  const OpcionMatricula({
    required this.cursoId,
    required this.cursoNombre,
    required this.grupoId,
    required this.numeroGrupo,
    required this.periodoId,
    required this.anio,
    required this.numeroPeriodo,
    required this.fechaInicio,
    required this.fechaFin,
    required this.profesorNombre,
    required this.horario,
    required this.cupo,
  });

  factory OpcionMatricula.desdeJson(Map<String, dynamic> json) =>
      OpcionMatricula(
        cursoId: _entero(json['cursoId'], 'cursoId'),
        cursoNombre: _texto(json['cursoNombre'], 'cursoNombre'),
        grupoId: _entero(json['grupoId'], 'grupoId'),
        numeroGrupo: _entero(json['numeroGrupo'], 'numeroGrupo'),
        periodoId: _entero(json['periodoId'], 'periodoId'),
        anio: _enteroOpcional(json['anio']),
        numeroPeriodo: _enteroOpcional(json['numeroPeriodo']),
        fechaInicio: _fecha(json['fechaInicio'], 'fechaInicio'),
        fechaFin: _fecha(json['fechaFin'], 'fechaFin'),
        profesorNombre: _texto(json['profesorNombre'], 'profesorNombre'),
        horario: _texto(json['horario'], 'horario'),
        cupo: _entero(json['cupo'], 'cupo'),
      );

  final int cursoId;
  final String cursoNombre;
  final int grupoId;
  final int numeroGrupo;
  final int periodoId;
  final int? anio;
  final int? numeroPeriodo;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final String profesorNombre;
  final String horario;
  final int cupo;

  String get periodo => anio != null && numeroPeriodo != null
      ? 'Período $numeroPeriodo de $anio'
      : 'Período $periodoId';
}

class MatriculaPropia {
  const MatriculaPropia({
    required this.id,
    required this.cursoId,
    required this.grupoId,
    required this.periodoId,
    required this.estado,
    required this.fechaMatricula,
    this.cursoNombre,
    this.numeroGrupo,
    this.horario,
    this.profesorNombre,
  });

  factory MatriculaPropia.desdeJson(Map<String, dynamic> json) =>
      MatriculaPropia(
        id: _entero(json['id'], 'id'),
        cursoId: _entero(json['cursoId'], 'cursoId'),
        grupoId: _entero(json['grupoId'], 'grupoId'),
        periodoId: _entero(json['periodoId'], 'periodoId'),
        estado: _texto(json['estado'], 'estado'),
        fechaMatricula: _fechaOpcional(json['fechaMatricula']),
        cursoNombre: _textoOpcional(json['cursoNombre']),
        numeroGrupo: _enteroOpcional(json['numeroGrupo']),
        horario: _textoOpcional(json['horario']),
        profesorNombre: _textoOpcional(json['profesorNombre']),
      );

  final int id;
  final int cursoId;
  final int grupoId;
  final int periodoId;
  final String estado;
  final DateTime? fechaMatricula;
  final String? cursoNombre;
  final int? numeroGrupo;
  final String? horario;
  final String? profesorNombre;
}

int _entero(Object? valor, String campo) {
  final resultado = _enteroOpcional(valor);
  if (resultado == null) throw FormatException('Campo inválido: $campo.');
  return resultado;
}

int? _enteroOpcional(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor);
  return null;
}

String _texto(Object? valor, String campo) {
  final resultado = _textoOpcional(valor);
  if (resultado == null) throw FormatException('Campo inválido: $campo.');
  return resultado;
}

String? _textoOpcional(Object? valor) =>
    valor is String && valor.trim().isNotEmpty ? valor.trim() : null;

DateTime _fecha(Object? valor, String campo) {
  final resultado = _fechaOpcional(valor);
  if (resultado == null) throw FormatException('Campo inválido: $campo.');
  return resultado;
}

DateTime? _fechaOpcional(Object? valor) =>
    valor is String ? DateTime.tryParse(valor) : null;
