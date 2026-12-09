import 'package:flutter/foundation.dart';

import '../domain/matricula.dart';
import '../domain/matricula_repository.dart';
import '../data/matricula_api.dart';
import '../../../core/sesion/sesion.dart';

class MatriculaController extends ChangeNotifier {
  MatriculaController(this._repositorio);
  final MatriculaRepository _repositorio;
  bool _activo = true;
  int _versionOpciones = 0, _versionPropias = 0;

  List<OpcionMatricula> opciones = const [];
  List<MatriculaPropia> matriculas = const [];
  bool cargandoOpciones = true, cargandoPropias = true;
  Object? errorOpciones, errorPropias;
  int? cursoId;
  OpcionMatricula? grupo;
  bool enviando = false;
  MatriculaPropia? resultado;
  OpcionMatricula? opcionResultado;
  bool resultadoVerificado = false;
  String? mensajeResultado;
  final Map<String, String> _bloqueos409 = {};
  final Map<String, OpcionMatricula> _enviosInciertos = {};

  String _clave(OpcionMatricula opcion) =>
      '${opcion.cursoId}|${opcion.grupoId}|${opcion.periodoId}';

  bool _esActiva(MatriculaPropia registro) =>
      registro.estado.trim().toUpperCase() == 'ACTIVA';

  bool get matriculaActivaSeleccionada {
    final seleccion = grupo;
    return seleccion != null && matriculas.any((registro) =>
        registro.cursoId == seleccion.cursoId &&
        registro.grupoId == seleccion.grupoId &&
        registro.periodoId == seleccion.periodoId &&
        _esActiva(registro));
  }

  String? get conflictoSeleccionado =>
      grupo == null ? null : _bloqueos409[_clave(grupo!)];

  OpcionMatricula? get opcionInciertaSeleccionada =>
      grupo == null ? null : _enviosInciertos[_clave(grupo!)];

  String _clasificarConflicto409(String mensaje) {
    final texto = mensaje.toLowerCase().replaceAll(RegExp(r'[áàä]'), 'a')
        .replaceAll(RegExp(r'[éèë]'), 'e').replaceAll(RegExp(r'[íìï]'), 'i')
        .replaceAll(RegExp(r'[óòö]'), 'o').replaceAll(RegExp(r'[úùü]'), 'u');
    if (RegExp(r'(duplicad|matriculas? activas?|matriculas? existentes?|ya existe|ya esta matriculad)')
        .hasMatch(texto)) return 'duplicidad';
    if (texto.contains('cupo') || texto.contains('capacidad')) return 'cupo';
    return 'desconocido';
  }

  void _actualizar(VoidCallback cambio) {
    cambio();
    notifyListeners();
  }

  Future<bool> cargarOpciones() async {
    final version = ++_versionOpciones;
    if (_activo) {
      _actualizar(() {
        cargandoOpciones = true;
        errorOpciones = null;
      });
    }
    try {
      final resultado = await _repositorio.opciones();
      if (!_activo || version != _versionOpciones) return false;
      _actualizar(() {
        opciones = resultado;
        if (cursoId != null && !resultado.any((o) => o.cursoId == cursoId)) {
          cursoId = null;
          grupo = null;
        } else if (grupo != null &&
            !resultado.any((o) => o.grupoId == grupo!.grupoId && o.cursoId == cursoId)) {
          grupo = null;
        }
      });
      return true;
    } catch (error) {
      if (_activo && version == _versionOpciones) {
        _actualizar(() => errorOpciones = error);
      }
      return false;
    } finally {
      if (_activo && version == _versionOpciones) {
        _actualizar(() => cargandoOpciones = false);
      }
    }
  }

  Future<bool> cargarPropias() async {
    final version = ++_versionPropias;
    if (_activo) {
      _actualizar(() {
        cargandoPropias = true;
        errorPropias = null;
      });
    }
    try {
      final resultado = await _repositorio.propias();
      if (!_activo || version != _versionPropias) return false;
      _actualizar(() => matriculas = resultado);
      return true;
    } catch (error) {
      if (_activo && version == _versionPropias) {
        _actualizar(() => errorPropias = error);
      }
      return false;
    } finally {
      if (_activo && version == _versionPropias) {
        _actualizar(() => cargandoPropias = false);
      }
    }
  }

  Future<void> registrar(OpcionMatricula opcion) async {
    if (enviando) return;
    if (matriculas.any((registro) => registro.cursoId == opcion.cursoId &&
        registro.grupoId == opcion.grupoId &&
        registro.periodoId == opcion.periodoId && _esActiva(registro))) {
      _actualizar(() => mensajeResultado =
          'Ya tienes una matrícula activa para este curso, grupo y período. Selecciona otra combinación.');
      return;
    }
    final bloqueo = _bloqueos409[_clave(opcion)];
    if (bloqueo != null) {
      _actualizar(() => mensajeResultado = bloqueo == 'duplicidad'
          ? 'Ya existe una matrícula activa para esta combinación.'
          : bloqueo == 'cupo'
              ? 'El grupo alcanzó su cupo máximo. Selecciona otro grupo.'
              : 'Esta combinación quedó bloqueada porque no se pudo identificar la causa del conflicto.');
      return;
    }
    if (_enviosInciertos.containsKey(_clave(opcion))) {
      _actualizar(() => mensajeResultado =
          'Consulta tus matrículas para esta combinación antes de volver a enviarla.');
      return;
    }
    _actualizar(() {
      this.enviando = true;
      this.mensajeResultado = null;
    });
    try {
      final consultaPreviaCorrecta = await cargarPropias();
      if (!_activo) return;
      if (!consultaPreviaCorrecta) {
        _actualizar(() => this.mensajeResultado =
            'No pudimos comprobar tus matrículas. No se envió la solicitud; actualiza la consulta e inténtalo de nuevo.');
        return;
      }
      if (matriculas.any((registro) =>
          registro.cursoId == opcion.cursoId &&
          registro.grupoId == opcion.grupoId &&
          registro.periodoId == opcion.periodoId && _esActiva(registro))) {
        _actualizar(() => this.mensajeResultado =
            'Ya tienes una matrícula activa para este curso, grupo y período. Selecciona otra combinación.');
        return;
      }
      final creada = await _repositorio.crear(
        cursoId: opcion.cursoId,
        grupoId: opcion.grupoId,
      );
      if (!_activo) return;
      _actualizar(() {
        this.resultado = creada;
        this.opcionResultado = opcion;
        this.resultadoVerificado = false;
        this.mensajeResultado =
            'El servidor confirmó la creación. Consultando el registro persistido…';
      });
      await verificarPersistencia();
    } on ResultadoMatriculaIncierto {
      if (!_activo) return;
      _actualizar(() {
        this.resultado = null;
        this.opcionResultado = opcion;
        this.resultadoVerificado = false;
        _enviosInciertos[_clave(opcion)] = opcion;
        this.mensajeResultado =
            'No recibimos respuesta del servidor. Consultaremos tus matrículas antes de permitir otro envío.';
      });
      await resolverEnvioIncierto(opcion);
    } on ErrorSesion catch (error) {
      if (_activo) _actualizar(() => this.mensajeResultado = error.mensaje);
    } on MatriculaApiError catch (error) {
      if (_activo && error.statusCode == 409) {
        final tipo = _clasificarConflicto409(error.mensaje);
        _bloqueos409[_clave(opcion)] = tipo;
        _enviosInciertos.remove(_clave(opcion));
        _actualizar(() => this.mensajeResultado = tipo == 'duplicidad'
            ? 'El servidor informó una matrícula duplicada para esta combinación.'
            : tipo == 'cupo'
                ? 'El grupo alcanzó su cupo máximo.'
                : 'El servidor informó un conflicto, pero no indicó su causa. Esta combinación quedó bloqueada.');
        final consultada = await cargarPropias();
        if (_activo && consultada && matriculas.any((registro) =>
            registro.cursoId == opcion.cursoId &&
            registro.grupoId == opcion.grupoId &&
            registro.periodoId == opcion.periodoId && _esActiva(registro))) {
          _bloqueos409[_clave(opcion)] = 'duplicidad';
          _actualizar(() => this.mensajeResultado =
              'Ya existe una matrícula activa para este curso, grupo y período.');
        }
      } else if (_activo) {
        _actualizar(() => this.mensajeResultado = error.mensaje);
      }
    } catch (_) {
      if (_activo) {
        _actualizar(() => this.mensajeResultado =
            'No se pudo completar la matrícula. Revisa tus matrículas antes de volver a intentarlo.');
      }
    } finally {
      if (_activo) _actualizar(() => this.enviando = false);
    }
  }

  Future<void> verificarPersistencia() async {
    final consultaCorrecta = await cargarPropias();
    if (!_activo) return;
    if (!consultaCorrecta) {
      _actualizar(() => this.mensajeResultado =
          'El servidor confirmó la creación, pero no pudimos consultar el registro persistido. Actualiza la consulta; no es necesario repetir el envío.');
      return;
    }
    final resultado = this.resultado;
    final opcion = this.opcionResultado;
    if (resultado == null || opcion == null) return;
    final encontrado = _buscarRegistro(resultado, opcion);
    if (encontrado == null) {
      _actualizar(() => this.mensajeResultado =
          'El servidor confirmó la creación, pero la consulta propia aún no devuelve el registro. Puedes actualizar la consulta sin volver a enviarlo.');
      return;
    }
    _actualizar(() {
      this.resultado = encontrado;
      this.resultadoVerificado = true;
      this.mensajeResultado = 'Matrícula creada y encontrada en tus registros.';
    });
  }

  Future<void> resolverEnvioIncierto(OpcionMatricula opcion) async {
    final consultaCorrecta = await cargarPropias();
    if (!_activo) return;
    if (!consultaCorrecta) {
      _actualizar(() => this.mensajeResultado =
          'No pudimos determinar el resultado. Actualiza “Mis matrículas” antes de intentar de nuevo.');
      return;
    }
    MatriculaPropia? encontrado;
    for (final registro in matriculas) {
      if (registro.cursoId == opcion.cursoId &&
          registro.grupoId == opcion.grupoId &&
          registro.periodoId == opcion.periodoId && _esActiva(registro)) {
        encontrado = registro;
        break;
      }
    }
    if (encontrado != null) {
      _enviosInciertos.remove(_clave(opcion));
      _actualizar(() {
        this.resultado = encontrado;
        this.resultadoVerificado = true;
        this.mensajeResultado =
            'Encontramos una matrícula propia para esa selección. Revisa el detalle antes de realizar otra operación.';
      });
      return;
    }
    _enviosInciertos.remove(_clave(opcion));
    _actualizar(() {
      this.mensajeResultado =
          'La consulta no encontró una matrícula para esa selección. Ya puedes revisar y confirmar manualmente si deseas volver a intentarlo.';
    });
  }

  MatriculaPropia? _buscarRegistro(
    MatriculaPropia respuestaPost,
    OpcionMatricula opcion,
  ) {
    for (final registro in matriculas) {
      if (registro.id == respuestaPost.id) return registro;
    }
    for (final registro in matriculas) {
      if (registro.cursoId == opcion.cursoId &&
          registro.grupoId == opcion.grupoId &&
          registro.periodoId == opcion.periodoId) {
        return registro;
      }
    }
    return null;
  }

  void nuevaMatricula() {
    _actualizar(() {
      cursoId = null;
      grupo = null;
      this.resultado = null;
      this.opcionResultado = null;
      this.resultadoVerificado = false;
      this.mensajeResultado = null;
    });
  }

  @override
  void dispose() {
    _activo = false;
    super.dispose();
  }
}
