class ErrorSesion implements Exception {
  const ErrorSesion(this.mensaje, {this.noAutorizado = false});
  final String mensaje;
  final bool noAutorizado;
}

/// El servidor pudo recibir el POST aunque el cliente no recibiera respuesta.
class ResultadoEnvioIncierto implements Exception {
  const ResultadoEnvioIncierto();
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

