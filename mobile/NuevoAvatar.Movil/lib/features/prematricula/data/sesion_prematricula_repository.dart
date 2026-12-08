import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/sesion/sesion.dart';
import '../domain/prematricula_repository.dart';

class SesionPrematriculaRepository implements PrematriculaRepository {
  SesionPrematriculaRepository(this._sesion);

  final Sesion _sesion;
  static const _ruta = '/gateway/mat/prematricula/propio';

  @override
  Future<Map<String, dynamic>> opciones() async {
    final respuesta = await _sesion.enviarConSesion('$_ruta/opciones');
    return _respuestaPrematricula(respuesta, 200);
  }

  @override
  Future<List<dynamic>> propias() async {
    final respuesta = await _sesion.enviarConSesion(_ruta);
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      throw const ErrorSesion('No se pudieron consultar las prematrículas.');
    }
    try {
      final datos = jsonDecode(respuesta.body);
      if (datos is List && datos.every((item) => item is Map<String, dynamic>)) {
        return datos;
      }
    } on FormatException {
      // Se informa una respuesta inválida sin mostrar su contenido.
    }
    throw const ErrorSesion('El servicio devolvió una respuesta inválida.');
  }

  @override
  Future<({int id, bool correoEnviado})> crear({
    required int carrera,
    required int curso,
    required int periodo,
    required String observaciones,
    required bool notificar,
  }) async {
    final respuesta = await _sesion.enviarConSesion(
      _ruta,
      crear: true,
      parametros: notificar ? {'notificar': 'true'} : null,
      cambios: {
        'carreraId': carrera,
        'cursos': [curso],
        'periodoId': periodo,
        'observaciones': observaciones.trim().isEmpty ? null : observaciones.trim(),
      },
      errorConexion: 'Se perdió la conexión antes de confirmar el resultado. Verifica las prematrículas registradas antes de volver a enviar.',
    );
    final datos = _respuestaPrematricula(respuesta, 201);
    final id = datos['id'];
    if (id is! int) {
      throw const ErrorSesion('El servicio no confirmó el número de prematrícula.');
    }
    return (id: id, correoEnviado: respuesta.headers['x-notificacion'] == 'ENVIADA');
  }

  Map<String, dynamic> _respuestaPrematricula(http.Response respuesta, int esperado) {
    Map<String, dynamic>? datos;
    try {
      final valor = jsonDecode(utf8.decode(respuesta.bodyBytes));
      if (valor is Map<String, dynamic>) datos = valor;
    } on FormatException {
      // Si el servicio devuelve otro formato, se conserva el estado HTTP.
    }
    if (respuesta.statusCode != esperado) {
      final detalle = datos?['error'];
      if ([400, 403, 404, 409, 422].contains(respuesta.statusCode) &&
          detalle is String && detalle.isNotEmpty) {
        throw ErrorSesion(detalle);
      }
      throw ErrorSesion('No se pudo completar la solicitud de prematrícula (HTTP ${respuesta.statusCode}).');
    }
    if (datos == null) {
      throw const ErrorSesion('El servicio devolvió una prematrícula inválida.');
    }
    return datos;
  }
}
