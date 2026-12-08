import 'package:flutter/foundation.dart';

import '../domain/finanzas.dart';
import '../domain/finanzas_repository.dart';

class PagosController extends ChangeNotifier {
  PagosController(this._crearRepositorio) {
    facturas = _crearRepositorio().facturas();
  }

  final FinanzasRepository Function() _crearRepositorio;
  late Future<List<Factura>> facturas;

  Future<void> actualizar() async {
    final consulta = _crearRepositorio().facturas();
    facturas = consulta;
    notifyListeners();
    try {
      await consulta;
    } catch (_) {
      // FutureBuilder muestra el error y permite reintentar.
    }
  }
}

class DetalleFacturaController extends ChangeNotifier {
  DetalleFacturaController(this._crearRepositorio, this.id) {
    factura = _crearRepositorio().factura(id);
    pagos = _crearRepositorio().pagos(id);
  }

  final FinanzasRepository Function() _crearRepositorio;
  final int id;
  late Future<Factura> factura;
  late Future<List<Pago>> pagos;

  void actualizarFactura() {
    factura = _crearRepositorio().factura(id);
    notifyListeners();
  }

  void actualizarPagos() {
    pagos = _crearRepositorio().pagos(id);
    notifyListeners();
  }
}
