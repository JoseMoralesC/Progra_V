abstract interface class ExpedienteRepository {
  Future<dynamic> obtener();
  Future<dynamic> provincias();
  Future<dynamic> cantones(int provincia);
  Future<dynamic> distritos(int provincia, int canton);
  Future<dynamic> guardar(Map<String, dynamic> cambios);
}
