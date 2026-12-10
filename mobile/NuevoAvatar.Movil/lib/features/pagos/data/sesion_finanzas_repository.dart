import 'dart:convert';

import '../../../core/sesion/sesion.dart';
import '../domain/finanzas.dart';
import '../domain/finanzas_repository.dart';

class SesionFinanzasRepository implements FinanzasRepository {
  SesionFinanzasRepository(this._sesion);
  final Sesion _sesion;

  Future<dynamic> _consultar(String ruta, {Map<String, String>? parametros}) async {
    final respuesta = await _sesion.enviarConSesion(ruta, parametros: parametros);
    if (respuesta.statusCode != 200) {
      throw const ErrorSesion('No se pudo consultar la información financiera.');
    }
    try {
      return jsonDecode(utf8.decode(respuesta.bodyBytes));
    } on FormatException {
      throw const ErrorSesion('El servicio devolvió una respuesta inválida.');
    }
  }

  @override
  Future<List<Factura>> facturas({bool pendientes = false}) async {
    final datos = await _consultar('/gateway/estudiante/facturas',
        parametros: pendientes ? {'estado': 'PENDIENTE'} : null);
    if (datos is List && datos.every((item) => item is Map<String, dynamic> &&
        (!pendientes || item['estado'] == 'PENDIENTE'))) {
      return datos.cast<Map<String, dynamic>>().map(Factura.new).toList();
    }
    throw const ErrorSesion('El servicio devolvió una lista de facturas inválida.');
  }

  @override
  Future<Factura> factura(int id) async {
    if (id <= 0) throw const ErrorSesion('La factura no es válida.');
    final datos = await _consultar('/gateway/estudiante/facturas/$id');
    if (datos is Map<String, dynamic>) return Factura(datos);
    throw const ErrorSesion('El servicio devolvió una factura inválida.');
  }

  @override
  Future<List<Pago>> pagos(int facturaId) async {
    if (facturaId <= 0) throw const ErrorSesion('La factura no es válida.');
    final datos = await _consultar('/gateway/estudiante/pagos',
        parametros: {'facturaId': '$facturaId'});
    if (datos is List && datos.every((item) => item is Map<String, dynamic>)) {
      return datos.cast<Map<String, dynamic>>().map(Pago.new).toList();
    }
    throw const ErrorSesion('El servicio devolvió una lista de pagos inválida.');
  }
}
