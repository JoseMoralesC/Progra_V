typedef OpcionPrematricula = ({int id, String nombre});
typedef CursoPrematricula = ({int id, String nombre, int carrera});

class OpcionesPrematricula {
  OpcionesPrematricula(Map<String, dynamic> opciones, List<dynamic> propias)
      : carreras = [
          for (final fila in opciones['carreras'] as List)
            (id: fila['id'] as int, nombre: fila['nombre'] as String),
        ],
        periodos = [
          for (final fila in opciones['periodos'] as List)
            (id: fila['id'] as int, nombre: "Período ${fila['id']} · ${fila['fechaInicio']}"),
        ],
        cursos = [
          for (final fila in opciones['cursos'] as List)
            (id: fila['id'] as int, nombre: fila['nombre'] as String, carrera: fila['carreraId'] as int),
        ],
        inscritos = {
          for (final fila in propias)
            for (final id in fila['cursos'] as List)
              (fila['periodoId'] as int, id as int),
        };

  final List<OpcionPrematricula> carreras;
  final List<OpcionPrematricula> periodos;
  final List<CursoPrematricula> cursos;
  final Set<(int, int)> inscritos;
}
