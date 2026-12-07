import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

const dominioEstudiante =
    String.fromEnvironment('DOMINIO_ESTUDIANTE', defaultValue: 'cuc.cr');
const _gateway =
    String.fromEnvironment('GATEWAY_URL', defaultValue: 'http://10.0.2.2:5080');

class ErrorSesion implements Exception {
  const ErrorSesion(this.mensaje, {this.noAutorizado = false});
  final String mensaje;
  final bool noAutorizado;
}

/// El servidor pudo recibir el POST aunque el cliente no recibiera respuesta.
class ResultadoMatriculaIncierto implements Exception {
  const ResultadoMatriculaIncierto();
}

class Tokens {
  const Tokens(this.acceso, this.refresco, this.usuario, this.vence);
  final String acceso;
  final String refresco;
  final String usuario;
  final DateTime vence;

  factory Tokens.desdeJson(Map<String, dynamic> json) {
    final acceso = json['access_token'];
    final refresco = json['refresh_token'];
    final usuario = json['usuarioID'];
    final fecha = DateTime.tryParse(json['expires_in']?.toString() ?? '');
    if (acceso is! String ||
        acceso.isEmpty ||
        refresco is! String ||
        refresco.isEmpty ||
        usuario is! String ||
        usuario.isEmpty ||
        fecha == null) {
      throw const ErrorSesion('El servicio devolvió una sesión incompleta.');
    }
    return Tokens(acceso, refresco, usuario, fecha);
  }

  Map<String, dynamic> aJson() => {
        'access_token': acceso,
        'refresh_token': refresco,
        'usuarioID': usuario,
        'expires_in': vence.toIso8601String(),
      };
}

class Sesion extends ChangeNotifier {
  Sesion() : _cliente = http.Client();

  final http.Client _cliente;
  final _almacen = const FlutterSecureStorage();
  static const _clave = 'sesion_estudiante';
  Tokens? _tokens;
  bool _recordar = false;
  bool cargando = true;
  String? nombre;
  String? aviso;
  Timer? _temporizador;
  int _version = 0;
  Future<Tokens>? _renovacion;
  Future<void> _operacionAlmacen = Future.value();

  bool get activa => _tokens != null && nombre != null;

  Uri _uri(String ruta) {
    final base = Uri.tryParse(_gateway);
    if (base == null ||
        !base.hasAuthority ||
        (base.scheme != 'https' && !(kDebugMode && base.scheme == 'http'))) {
      throw const ErrorSesion('La dirección del servicio no es válida.');
    }
    return base.resolve(ruta);
  }

  Map<String, String> _cabeceras(
          [Map<String, String> adicionales = const {}]) =>
      {
        if (kDebugMode && Uri.tryParse(_gateway)?.host == '10.0.2.2')
          'Host': 'localhost:5080',
        ...adicionales,
      };

  Future<http.Response> _enviar(
      Future<http.Response> Function() operacion, {
      String errorConexion = 'No se pudo conectar con el servicio. Inténtalo nuevamente.',
    }) async {
    try {
      return await operacion().timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw ErrorSesion(errorConexion);
    } on http.ClientException {
      throw ErrorSesion(errorConexion);
    }
  }

  Map<String, dynamic> _leer(http.Response respuesta, {bool login = false}) {
    if (respuesta.statusCode == 401) {
      throw ErrorSesion(
          login
              ? 'Usuario y/o contraseña incorrectos'
              : 'La sesión venció. Inicia sesión nuevamente.',
          noAutorizado: true);
    }
    if (respuesta.statusCode == 403) {
      throw const ErrorSesion('La cuenta no tiene acceso de estudiante.',
          noAutorizado: true);
    }
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      throw const ErrorSesion(
          'No se pudo completar la operación. Inténtalo nuevamente.');
    }
    try {
      final datos = jsonDecode(respuesta.body);
      if (datos is Map<String, dynamic>) return datos;
    } on FormatException {/* Se informa el error sin mostrar la respuesta. */}
    throw const ErrorSesion('El servicio devolvió una respuesta inválida.');
  }

  Future<void> iniciar(String email, String contrasena, bool recordar) async {
    final usuario = email.trim().toLowerCase();
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(usuario) ||
        usuario.split('@').last != dominioEstudiante.toLowerCase()) {
      throw ErrorSesion(
          'Ingresa un correo válido del dominio $dominioEstudiante.');
    }
    if (contrasena.trim().isEmpty)
      throw const ErrorSesion('Ingresa tu contraseña.');
    await _borrar();
    final version = _version;
    final respuesta = await _enviar(() => _cliente.post(
        _uri('/gateway/auth/login'),
        headers: _cabeceras({'usuario': usuario, 'contrasena': contrasena})));
    final tokens = Tokens.desdeJson(_leer(respuesta, login: true));
    final identidad = await _identidad(tokens);
    if (version != _version)
      throw const ErrorSesion('La sesión cambió. Inténtalo nuevamente.');
    _recordar = recordar;
    if (recordar) await _guardar(tokens, version);
    if (version != _version) return;
    _tokens = tokens;
    nombre = identidad;
    aviso = null;
    _programarRenovacion();
    notifyListeners();
  }

  Uri get gateway => _uri('/');

  Future<http.Response> consultarAcademico(Uri uri) {
    const rutas = {
      '/gateway/mat/matricula/propia',
      '/gateway/mat/obtenernotas/propias',
      '/gateway/mat/historialacademico/propio',
    };
    if (!rutas.contains(uri.path)) {
      throw const ErrorSesion('La ruta académica no está disponible.');
    }
    final destino = _uri(uri.path)
        .replace(query: uri.hasQuery ? uri.query : null);
    return _solicitarConSesion(
      (tokens) => _enviar(
        () => _cliente.get(
          destino,
          headers: _cabeceras({'Authorization': 'Bearer ${tokens.acceso}'}),
        ),
      ),
    );
  }

  Future<http.Response> consultarOpcionesMatricula() =>
      _consultarMatriculaPropia('/gateway/mat/matricula/propia/opciones');

  Future<http.Response> consultarMatriculasPropias() =>
      _consultarMatriculaPropia('/gateway/mat/matricula/propia');

  Future<http.Response> _consultarMatriculaPropia(String ruta) {
    const rutas = {
      '/gateway/mat/matricula/propia/opciones',
      '/gateway/mat/matricula/propia',
    };
    if (!rutas.contains(ruta)) {
      throw const ErrorSesion('La ruta de matrícula no está disponible.');
    }
    return _solicitarConSesion(
      (tokens) => _enviar(
        () => _cliente.get(
          _uri(ruta),
          headers: _cabeceras({'Authorization': 'Bearer ${tokens.acceso}'}),
        ),
      ),
    );
  }

  Future<http.Response> registrarMatriculaPropia({
    required int cursoId,
    required int grupoId,
  }) {
    if (cursoId <= 0 || grupoId <= 0) {
      throw ArgumentError('Los identificadores seleccionados no son válidos.');
    }
    return _solicitarConSesion((tokens) async {
      try {
        return await _cliente
            .post(
              _uri('/gateway/mat/matricula/propia'),
              headers: _cabeceras({
                'Authorization': 'Bearer ${tokens.acceso}',
                'Content-Type': 'application/json',
              }),
              body: jsonEncode({'cursoId': cursoId, 'grupoId': grupoId}),
            )
            .timeout(const Duration(seconds: 15));
      } on TimeoutException {
        throw const ResultadoMatriculaIncierto();
      } on http.ClientException {
        throw const ResultadoMatriculaIncierto();
      }
    });
  }

  Future<http.Response> _solicitarConSesion(
    Future<http.Response> Function(Tokens) enviar,
  ) async {
    final version = _version;
    var tokens = _tokens;
    if (tokens == null || !activa) {
      throw const ErrorSesion(
        'Inicia sesi\u00f3n nuevamente.',
        noAutorizado: true,
      );
    }
    if (!tokens.vence.isAfter(
      DateTime.now().add(const Duration(seconds: 30)),
    )) {
      tokens = await renovar();
    }
    var respuesta = await enviar(tokens);
    if (respuesta.statusCode == 401 && version == _version) {
      final actual = _tokens;
      tokens = actual != null && actual.acceso != tokens.acceso
          ? actual
          : await renovar();
      respuesta = await enviar(tokens);
    }
    if (version != _version)
      throw const ErrorSesion(
        'La sesi\u00f3n cambi\u00f3.',
        noAutorizado: true,
      );
    if (respuesta.statusCode == 401) {
      await _borrar();
      aviso = 'La sesi\u00f3n venci\u00f3. Inicia sesi\u00f3n nuevamente.';
      notifyListeners();
      throw ErrorSesion(aviso!, noAutorizado: true);
    }
    return respuesta;
  }

  Future<dynamic> solicitarExpediente(
    String ruta, {
    Map<String, dynamic>? cambios,
  }) async {
    final esExpediente = ruta == '/gateway/expediente/propio';
    final esDireccion = RegExp(
      r'^/gateway/carga/direccion/(provincias|cantones/[0-9]+|distritos/[0-9]+/[0-9]+)$',
    ).hasMatch(ruta);
    if ((!esExpediente && !esDireccion) || (cambios != null && !esExpediente)) {
      throw const ErrorSesion('La ruta solicitada no est\u00e1 disponible.');
    }
    Future<http.Response> enviar(Tokens actual) {
      final cabeceras = _cabeceras({
        'Authorization': 'Bearer ${actual.acceso}',
        if (cambios != null) 'Content-Type': 'application/json',
      });
      return cambios == null
          ? _enviar(() => _cliente.get(_uri(ruta), headers: cabeceras))
          : _enviar(
              () => _cliente.put(
                _uri(ruta),
                headers: cabeceras,
                body: jsonEncode(cambios),
              ),
            );
    }

    final respuesta = await _solicitarConSesion(enviar);
    if (respuesta.statusCode == 404)
      throw const ErrorSesion(
        'No se encontr\u00f3 la informaci\u00f3n solicitada.',
      );
    if (respuesta.statusCode == 403)
      throw const ErrorSesion('No tienes permiso para esta operaci\u00f3n.');
    if (respuesta.statusCode == 409)
      throw const ErrorSesion(
        'No se pudo confirmar el expediente asociado a tu cuenta.',
      );
    if (respuesta.statusCode == 400)
      throw const ErrorSesion(
        'Revisa los tel\u00e9fonos y la direcci\u00f3n seleccionada.',
      );
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      throw const ErrorSesion(
        'No se pudo consultar el servicio. Int\u00e9ntalo nuevamente.',
      );
    }
    try {
      return jsonDecode(utf8.decode(respuesta.bodyBytes));
    } on FormatException {
      throw const ErrorSesion(
        'El servicio devolvi\u00f3 una respuesta inv\u00e1lida.',
      );
    }
  }

  Future<Map<String, dynamic>> opcionesPrematricula() async {
    final respuesta = await _solicitarConSesion((tokens) => _enviar(
          () => _cliente.get(_uri('/gateway/mat/prematricula/propio/opciones'),
              headers: _cabeceras({'Authorization': 'Bearer ${tokens.acceso}'})),
        ));
    return _respuestaPrematricula(respuesta, 200);
  }

  Future<({int id, bool correoEnviado})> crearPrematricula({
    required int carrera,
    required int curso,
    required int periodo,
    required String observaciones,
    required bool notificar,
  }) async {
    final ruta = _uri('/gateway/mat/prematricula/propio');
    final respuesta = await _solicitarConSesion((tokens) => _enviar(
          () => _cliente.post(
            notificar ? ruta.replace(queryParameters: {'notificar': 'true'}) : ruta,
            headers: _cabeceras({
              'Authorization': 'Bearer ${tokens.acceso}',
              'Content-Type': 'application/json',
            }),
            body: jsonEncode({
              'carreraId': carrera,
              'cursos': [curso],
              'periodoId': periodo,
              'observaciones': observaciones.trim().isEmpty ? null : observaciones.trim(),
            }),
          ),
          errorConexion: 'Se perdió la conexión antes de confirmar el resultado. Verifica las prematrículas registradas antes de volver a enviar.',
        ));
    final datos = _respuestaPrematricula(respuesta, 201);
    final id = datos['id'];
    if (id is! int) throw const ErrorSesion('El servicio no confirmó el número de prematrícula.');
    return (id: id, correoEnviado: respuesta.headers['x-notificacion'] == 'ENVIADA');
  }

  Map<String, dynamic> _respuestaPrematricula(http.Response respuesta, int esperado) {
    Map<String, dynamic>? datos;
    try {
      final valor = jsonDecode(utf8.decode(respuesta.bodyBytes));
      if (valor is Map<String, dynamic>) datos = valor;
    } on FormatException {
      // Si el servicio devuelve otro formato, se conserva el estado HTTP.
    }
    if (respuesta.statusCode != esperado) {
      final detalle = datos?['error'];
      if ([400, 403, 404, 409, 422].contains(respuesta.statusCode) && detalle is String && detalle.isNotEmpty) {
        throw ErrorSesion(detalle);
      }
      throw ErrorSesion('No se pudo completar la solicitud de prematrícula (HTTP ${respuesta.statusCode}).');
    }
    if (datos == null) throw const ErrorSesion('El servicio devolvió una prematrícula inválida.');
    return datos;
  }

  Future<int> contarFacturasPendientes() async {
    final destino = _uri('/gateway/estudiante/facturas')
        .replace(queryParameters: {'estado': 'PENDIENTE'});
    final respuesta = await _solicitarConSesion(
      (tokens) => _enviar(
        () => _cliente.get(
          destino,
          headers: _cabeceras({'Authorization': 'Bearer ${tokens.acceso}'}),
        ),
      ),
    );
    if (respuesta.statusCode != 200) {
      throw const ErrorSesion('No se pudieron consultar las facturas.');
    }
    try {
      final datos = jsonDecode(utf8.decode(respuesta.bodyBytes));
      if (datos is List &&
          datos.every((item) => item is Map && item['estado'] == 'PENDIENTE')) {
        return datos.length;
      }
    } on FormatException {
      // Se informa una respuesta inválida sin mostrar su contenido.
    }
    throw const ErrorSesion('El servicio devolvió una respuesta inválida.');
  }

  Future<List<dynamic>> obtenerPrematriculas() async {
    final respuesta = await _solicitarConSesion(
      (tokens) => _enviar(
        () => _cliente.get(
          _uri('/gateway/mat/prematricula/propio'),
          headers: _cabeceras({'Authorization': 'Bearer ${tokens.acceso}'}),
        ),
      ),
    );
    if (respuesta.statusCode < 200 || respuesta.statusCode >= 300) {
      throw const ErrorSesion(
        'No se pudieron consultar las prematr\u00edculas.',
      );
    }
    try {
      final datos = jsonDecode(respuesta.body);
      if (datos is List && datos.every((item) => item is Map<String, dynamic>))
        return datos;
    } on FormatException {
      /* Respuesta inv\u00e1lida. */
    }
    throw const ErrorSesion(
      'El servicio devolvi\u00f3 una respuesta inv\u00e1lida.',
    );
  }

  Future<String> _identidad(Tokens tokens) async {
    final respuesta = await _enviar(() => _cliente.get(
        _uri('/gateway/auth/sesion'),
        headers: _cabeceras({'Authorization': 'Bearer ${tokens.acceso}'})));
    final datos = _leer(respuesta);
    if (datos['rol'] != 'ESTUDIANTE' ||
        datos['estudianteId'] == null ||
        (datos['usuarioID'] as String?)?.toLowerCase() !=
            tokens.usuario.toLowerCase()) {
      throw const ErrorSesion('La cuenta no tiene acceso de estudiante.',
          noAutorizado: true);
    }
    final nombre = datos['nombre'];
    if (nombre is! String || nombre.trim().isEmpty)
      throw const ErrorSesion('El servicio devolvió una sesión incompleta.');
    return nombre;
  }

  Future<void> restaurar() async {
    cargando = true;
    aviso = null;
    notifyListeners();
    try {
      final guardado = await _almacen.read(key: _clave);
      if (guardado == null) return;
      final datos = jsonDecode(guardado);
      if (datos is! Map<String, dynamic>) throw const FormatException();
      var tokens = Tokens.desdeJson(datos);
      final version = _version;
      _recordar = true;
      if (!tokens.vence
          .isAfter(DateTime.now().add(const Duration(seconds: 30)))) {
        tokens = await _renovarTokens(tokens);
        await _guardar(tokens, version);
      }
      String identidad;
      try {
        identidad = await _identidad(tokens);
      } on ErrorSesion catch (error) {
        if (!error.noAutorizado) rethrow;
        tokens = await _renovarTokens(tokens);
        await _guardar(tokens, version);
        identidad = await _identidad(tokens);
      }
      if (version != _version) return;
      _tokens = tokens;
      nombre = identidad;
      _programarRenovacion();
    } on ErrorSesion catch (error) {
      if (error.noAutorizado) await _borrar();
      aviso = error.mensaje;
    } on FormatException {
      await _borrar();
      aviso = 'No se pudo recuperar la sesión. Inicia sesión nuevamente.';
    } catch (_) {
      aviso = 'No se pudo recuperar la sesión. Inténtalo nuevamente.';
    } finally {
      cargando = false;
      notifyListeners();
    }
  }

  Future<Tokens> _renovarTokens(Tokens anterior) async {
    final respuesta = await _enviar(() => _cliente.post(
        _uri('/gateway/auth/refresh'),
        headers: _cabeceras({'Content-Type': 'application/json'}),
        body: jsonEncode({'refresh_token': anterior.refresco})));
    final nuevos = Tokens.desdeJson(_leer(respuesta));
    if (nuevos.usuario.toLowerCase() != anterior.usuario.toLowerCase()) {
      throw const ErrorSesion('La sesión no corresponde a la cuenta.',
          noAutorizado: true);
    }
    return nuevos;
  }

  Future<Tokens> renovar() {
    final pendiente = _renovacion;
    if (pendiente != null) return pendiente;
    final anterior = _tokens;
    if (anterior == null)
      return Future.error(
          const ErrorSesion('Inicia sesión nuevamente.', noAutorizado: true));
    final version = _version;
    late Future<Tokens> futuro;
    futuro = () async {
      try {
        final nuevos = await _renovarTokens(anterior);
        if (version != _version)
          throw const ErrorSesion('La sesión cambió.', noAutorizado: true);
        if (_recordar) await _guardar(nuevos, version);
        if (version != _version)
          throw const ErrorSesion('La sesión cambió.', noAutorizado: true);
        _tokens = nuevos;
        _programarRenovacion();
        return nuevos;
      } on ErrorSesion catch (error) {
        if (version == _version && error.noAutorizado) {
          await _borrar();
          aviso = error.mensaje;
          notifyListeners();
        }
        rethrow;
      } finally {
        if (identical(_renovacion, futuro)) _renovacion = null;
      }
    }();
    return _renovacion = futuro;
  }

  void _programarRenovacion() {
    _temporizador?.cancel();
    final tokens = _tokens;
    if (tokens == null) return;
    final espera =
        tokens.vence.difference(DateTime.now()) - const Duration(seconds: 30);
    _temporizador = Timer(espera.isNegative ? Duration.zero : espera, () async {
      try {
        await renovar();
      } catch (_) {
        if (_tokens == null) return;
        if (!_tokens!.vence.isAfter(DateTime.now())) {
          _tokens = null;
          nombre = null;
          aviso = 'La sesi\u00f3n venci\u00f3. Inicia sesi\u00f3n nuevamente.';
          notifyListeners();
        } else {
          _temporizador =
              Timer(const Duration(seconds: 10), _programarRenovacion);
        }
      }
    });
  }

  Future<void> salir() async {
    final token = _tokens?.acceso;
    try {
      await _borrar();
    } catch (_) {
      aviso =
          'No se pudieron borrar las credenciales guardadas del dispositivo.';
      notifyListeners();
      return;
    }
    notifyListeners();
    if (token == null) return;
    try {
      final respuesta = await _enviar(() => _cliente.post(
          _uri('/gateway/auth/logout'),
          headers: _cabeceras({'Authorization': 'Bearer $token'})));
      if (respuesta.statusCode < 200 || respuesta.statusCode >= 300)
        throw const ErrorSesion('No se pudo confirmar la salida.');
    } on ErrorSesion {
      aviso =
          'La sesión se cerró en este dispositivo. No se pudo confirmar la salida en el servidor.';
      notifyListeners();
    }
  }

  Future<void> _guardar(Tokens tokens, int version) {
    final operacion = _operacionAlmacen.then((_) async {
      if (version == _version)
        await _almacen.write(key: _clave, value: jsonEncode(tokens.aJson()));
    });
    _operacionAlmacen = operacion.catchError((_) {});
    return operacion;
  }

  Future<void> _borrar() async {
    _version++;
    _temporizador?.cancel();
    _tokens = null;
    _renovacion = null;
    nombre = null;
    _recordar = false;
    final operacion =
        _operacionAlmacen.then((_) => _almacen.delete(key: _clave));
    _operacionAlmacen = operacion.catchError((_) {});
    await operacion;
  }

  @override
  void dispose() {
    _temporizador?.cancel();
    _cliente.close();
    super.dispose();
  }
}
