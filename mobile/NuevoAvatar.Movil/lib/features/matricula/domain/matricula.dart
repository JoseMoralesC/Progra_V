/// El servidor pudo recibir la solicitud aunque el cliente no obtuviera respuesta.
class ResultadoMatriculaIncierto implements Exception {
  const ResultadoMatriculaIncierto();
}

class OpcionMatricula {
  const OpcionMatricula({
    required this.cursoId,
    required this.cursoNombre,
    required this.grupoId,
    required this.numeroGrupo,
    required this.periodoId,
    required this.anio,
    required this.numeroPeriodo,
    required this.fechaInicio,
    required this.fechaFin,
    required this.profesorNombre,
    required this.horario,
    required this.cupo,
  });

  factory OpcionMatricula.desdeJson(Map<String, dynamic> json) =>
      OpcionMatricula(
        cursoId: _entero(json['cursoId'], 'cursoId'),
        cursoNombre: _texto(json['cursoNombre'], 'cursoNombre'),
        grupoId: _entero(json['grupoId'], 'grupoId'),
        numeroGrupo: _entero(json['numeroGrupo'], 'numeroGrupo'),
        periodoId: _entero(json['periodoId'], 'periodoId'),
        anio: _enteroOpcional(json['anio']),
        numeroPeriodo: _enteroOpcional(json['numeroPeriodo']),
        fechaInicio: _fecha(json['fechaInicio'], 'fechaInicio'),
        fechaFin: _fecha(json['fechaFin'], 'fechaFin'),
        profesorNombre: _texto(json['profesorNombre'], 'profesorNombre'),
        horario: _texto(json['horario'], 'horario'),
        cupo: _entero(json['cupo'], 'cupo'),
      );

  final int cursoId;
  final String cursoNombre;
  final int grupoId;
  final int numeroGrupo;
  final int periodoId;
  final int? anio;
  final int? numeroPeriodo;
  final DateTime fechaInicio;
  final DateTime fechaFin;
  final String profesorNombre;
  final String horario;
  final int cupo;

  String get periodo => anio != null && numeroPeriodo != null
      ? 'Período $numeroPeriodo de $anio'
      : 'Período $periodoId';
}

class MatriculaPropia {
  const MatriculaPropia({
    required this.id,
    required this.cursoId,
    required this.grupoId,
    required this.periodoId,
    required this.estado,
    required this.fechaMatricula,
    this.cursoNombre,
    this.numeroGrupo,
    this.horario,
    this.profesorNombre,
  });

  factory MatriculaPropia.desdeJson(Map<String, dynamic> json) =>
      MatriculaPropia(
        id: _entero(json['id'], 'id'),
        cursoId: _entero(json['cursoId'], 'cursoId'),
        grupoId: _entero(json['grupoId'], 'grupoId'),
        periodoId: _entero(json['periodoId'], 'periodoId'),
        estado: _texto(json['estado'], 'estado'),
        fechaMatricula: _fechaOpcional(json['fechaMatricula']),
        cursoNombre: _textoOpcional(json['cursoNombre']),
        numeroGrupo: _enteroOpcional(json['numeroGrupo']),
        horario: _textoOpcional(json['horario']),
        profesorNombre: _textoOpcional(json['profesorNombre']),
      );

  final int id;
  final int cursoId;
  final int grupoId;
  final int periodoId;
  final String estado;
  final DateTime? fechaMatricula;
  final String? cursoNombre;
  final int? numeroGrupo;
  final String? horario;
  final String? profesorNombre;
}

int _entero(Object? valor, String campo) {
  final resultado = _enteroOpcional(valor);
  if (resultado == null) throw FormatException('Campo inválido: $campo.');
  return resultado;
}

int? _enteroOpcional(Object? valor) {
  if (valor is int) return valor;
  if (valor is num) return valor.toInt();
  if (valor is String) return int.tryParse(valor);
  return null;
}

String _texto(Object? valor, String campo) {
  final resultado = _textoOpcional(valor);
  if (resultado == null) throw FormatException('Campo inválido: $campo.');
  return resultado;
}

String? _textoOpcional(Object? valor) =>
    valor is String && valor.trim().isNotEmpty ? valor.trim() : null;

DateTime _fecha(Object? valor, String campo) {
  final resultado = _fechaOpcional(valor);
  if (resultado == null) throw FormatException('Campo inválido: $campo.');
  return resultado;
}

DateTime? _fechaOpcional(Object? valor) =>
    valor is String ? DateTime.tryParse(valor) : null;
