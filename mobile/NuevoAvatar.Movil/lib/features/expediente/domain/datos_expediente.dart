class DatosExpediente {
  const DatosExpediente(this._datos);

  final Map<String, dynamic> _datos;

  dynamic get nombreCompleto => _datos['nombreCompleto'];
  dynamic get email => _datos['email'];
  dynamic get tipoIdentificacion => _datos['tipoIdentificacion'];
  dynamic get identificacion => _datos['identificacion'];
  dynamic get fechaNacimiento => _datos['fechaNacimiento'];
  dynamic get telefonos => _datos['telefonos'];
  dynamic get otrasSenas => _datos['otrasSenas'];
  int? get provinciaId => _datos['provinciaId'] as int?;
  int? get cantonId => _datos['cantonId'] as int?;
  int? get distritoId => _datos['distritoId'] as int?;
}
