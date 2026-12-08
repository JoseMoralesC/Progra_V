class OpcionDireccion {
  const OpcionDireccion(this._datos);

  final Map<String, dynamic> _datos;

  dynamic valor(String campo) => _datos[campo];
  dynamic get nombre => _datos['nombre'];
}
