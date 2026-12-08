import 'finanzas.dart';

abstract interface class FinanzasRepository {
  Future<List<Factura>> facturas({bool pendientes = false});
  Future<Factura> factura(int id);
  Future<List<Pago>> pagos(int facturaId);
}
