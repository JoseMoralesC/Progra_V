class MisCursosError implements Exception {
  const MisCursosError(this.mensaje);

  final String mensaje;
}

class CursoMatriculado {
  const CursoMatriculado({
    required this.id,
    required this.cursoId,
    required this.grupoId,
    required this.periodoId,
    required this.nombre,
    this.numeroGrupo,
    this.profesor,
    this.horario,
  });

  factory CursoMatriculado.fromJson(Map<String, dynamic> json) {
    final cursoId = json['cursoId'] as int;
    return CursoMatriculado(
      id: json['id'] as int,
      cursoId: cursoId,
      grupoId: json['grupoId'] as int,
      periodoId: json['periodoId'] as int,
      nombre: texto(json['cursoNombre']) ?? 'Curso $cursoId',
      numeroGrupo: json['numeroGrupo'] as int?,
      profesor: texto(json['profesorNombre']),
      horario: texto(json['horario']),
    );
  }

  final int id;
  final int cursoId;
  final int grupoId;
  final int periodoId;
  final String nombre;
  final int? numeroGrupo;
  final String? profesor;
  final String? horario;

  String get grupo => 'Grupo ${numeroGrupo ?? grupoId}';
}

class NotaCurso {
  const NotaCurso({
    required this.matriculaId,
    required this.rubro,
    required this.nota,
    required this.porcentaje,
  });

  factory NotaCurso.fromJson(Map<String, dynamic> json) => NotaCurso(
    matriculaId: json['matriculaId'] as int,
    rubro: texto(json['rubro']) ?? 'Rubro',
    nota: json['nota'] as num,
    porcentaje: json['porcentaje'] as num,
  );

  final int matriculaId;
  final String rubro;
  final num nota;
  final num porcentaje;
}

class IntentoAcademico {
  const IntentoAcademico({
    required this.matriculaId,
    required this.cursoId,
    required this.periodoId,
    this.anio,
    this.numeroPeriodo,
    this.promedio,
  });

  factory IntentoAcademico.fromJson(Map<String, dynamic> json) =>
      IntentoAcademico(
        matriculaId: json['matriculaId'] as int,
        cursoId: json['codigoCurso'] as int,
        periodoId: json['periodoId'] as int,
        anio: json['anio'] as int?,
        numeroPeriodo: json['numeroPeriodo'] as int?,
        promedio: json['promedio'] as num?,
      );

  final int matriculaId;
  final int cursoId;
  final int periodoId;
  final int? anio;
  final int? numeroPeriodo;
  final num? promedio;

  String get periodo => anio == null || numeroPeriodo == null
      ? 'Período $periodoId'
      : 'Período $numeroPeriodo de $anio';
}

String? texto(Object? dato) {
  if (dato is! String || dato.trim().isEmpty) return null;
  return dato.trim();
}
