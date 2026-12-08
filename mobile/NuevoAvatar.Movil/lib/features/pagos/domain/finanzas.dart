class Factura {
  const Factura(this._datos);
  final Map<String, dynamic> _datos;

  dynamic operator [](String campo) => _datos[campo];
}

class Pago {
  const Pago(this._datos);
  final Map<String, dynamic> _datos;

  dynamic operator [](String campo) => _datos[campo];
}
