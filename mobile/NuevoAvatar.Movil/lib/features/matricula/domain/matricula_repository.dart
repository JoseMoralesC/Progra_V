import 'matricula.dart';

abstract interface class MatriculaRepository {
  Future<List<OpcionMatricula>> opciones();
  Future<List<MatriculaPropia>> propias();
  Future<MatriculaPropia> crear({required int cursoId, required int grupoId});
}
