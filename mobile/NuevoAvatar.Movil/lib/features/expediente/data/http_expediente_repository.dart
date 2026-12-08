import 'dart:convert';

import '../../../core/sesion/sesion.dart';
import '../domain/expediente_repository.dart';

class HttpExpedienteRepository implements ExpedienteRepository {
  HttpExpedienteRepository(this._sesion);

  final Sesion _sesion;

  @override
  Future<dynamic> obtener() => _solicitar('/gateway/expediente/propio');

  @override
  Future<dynamic> provincias() => _solicitar('/gateway/carga/direccion/provincias');

  @override
  Future<dynamic> cantones(int provincia) =>
      _solicitar('/gateway/carga/direccion/cantones/$provincia');

  @override
  Future<dynamic> distritos(int provincia, int canton) =>
      _solicitar('/gateway/carga/direccion/distritos/$provincia/$canton');

  @override
  Future<dynamic> guardar(Map<String, dynamic> cambios) =>
      _solicitar('/gateway/expediente/propio', cambios: cambios);

  Future<dynamic> _solicitar(
    String ruta, {
    Map<String, dynamic>? cambios,
  }) async {
    final esExpediente = ruta == '/gateway/expediente/propio';
    final esDireccion = RegExp(
      r'^/gateway/carga/direccion/(provincias|cantones/[0-9]+|distritos/[0-9]+/[0-9]+)$',
    ).hasMatch(ruta);
    if ((!esExpediente && !esDireccion) || (cambios != null && !esExpediente)) {
      throw const ErrorSesion('La ruta solicitada no est\u00e1 disponible.');
    }
    final respuesta = await _sesion.enviarConSesion(ruta, cambios: cambios);
    if (respuesta.statusCode == 404)
      throw const ErrorSesion(
        'No se encontr\u00f3 la informaci\u00f3n solicitada.',
      );
    if (respuesta.statusCode == 403)
      throw const ErrorSesion('No tienes permiso para esta operaci\u00f3n.');
    if (respuesta.statusCode == 409)
      throw const ErrorSesion(
        'No se pudo confirmar el expediente asociado a tu cuenta.',
      );
    if (respuesta.statusCode == 400)
      throw const ErrorSesion(
        'Revisa los tel\u00e9fonos y la direcci\u00f3n seleccionada.',
      );
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      throw const ErrorSesion(
        'No se pudo consultar el servicio. Int\u00e9ntalo nuevamente.',
      );
    }
    try {
      return jsonDecode(utf8.decode(respuesta.bodyBytes));
    } on FormatException {
      throw const ErrorSesion(
        'El servicio devolvi\u00f3 una respuesta inv\u00e1lida.',
      );
    }
  }

}
