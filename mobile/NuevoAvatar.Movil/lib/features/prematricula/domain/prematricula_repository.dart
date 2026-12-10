abstract interface class PrematriculaRepository {
  Future<Map<String, dynamic>> opciones();
  Future<List<dynamic>> propias();
  Future<({int id, bool correoEnviado})> crear({
    required int carrera,
    required int curso,
    required int periodo,
    required String observaciones,
    required bool notificar,
  });
}
