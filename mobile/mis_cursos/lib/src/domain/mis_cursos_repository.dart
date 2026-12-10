import 'modelos.dart';

abstract interface class MisCursosRepository {
  Future<List<CursoMatriculado>> cursosActuales();
  Future<List<NotaCurso>> notas(CursoMatriculado curso);
  Future<List<IntentoAcademico>> historial(CursoMatriculado curso);
}
