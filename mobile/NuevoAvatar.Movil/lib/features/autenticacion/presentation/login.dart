import 'package:flutter/material.dart';

import '../../../core/sesion/sesion.dart';

class Login extends StatefulWidget {
  const Login({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<Login> createState() => _LoginState();
}

class _LoginState extends State<Login> {
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  bool _recordar = false;
  bool _ocupado = false;
  bool _cargandoCredenciales = true;
  bool _ocultar = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _cargarCredenciales();
  }

  Future<void> _cargarCredenciales() async {
    try {
      final credenciales = await widget.sesion.credencialesGuardadas();
      if (!mounted) return;
      if (credenciales != null) {
        _correo.text = credenciales.correo;
        _contrasena.text = credenciales.contrasena;
        _recordar = true;
      }
    } catch (_) {
      if (mounted) _error = 'No se pudieron leer las credenciales guardadas.';
    } finally {
      if (mounted) setState(() => _cargandoCredenciales = false);
    }
  }

  Future<void> _cambiarRecordar(bool valor) async {
    if (valor) {
      setState(() => _recordar = true);
      return;
    }
    setState(() => _ocupado = true);
    try {
      await widget.sesion.borrarCredencialesGuardadas();
      if (mounted) setState(() { _recordar = false; _error = null; });
    } catch (_) {
      if (mounted) setState(() => _error = 'No se pudieron borrar las credenciales guardadas.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    super.dispose();
  }

  Future<void> _ingresar() async {
    if (_ocupado || _cargandoCredenciales) return;
    setState(() {
      _ocupado = true;
      _error = null;
    });
    try {
      await widget.sesion.iniciar(_correo.text, _contrasena.text, _recordar);
      if (mounted) _contrasena.clear();
    } on ErrorSesion catch (error) {
      if (mounted) setState(() => _error = error.mensaje);
    } catch (_) {
      if (mounted)
        setState(
            () => _error = 'No se pudo iniciar sesión. Inténtalo nuevamente.');
    } finally {
      if (mounted) setState(() => _ocupado = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Nuevo Avatar',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall),
                    const SizedBox(height: 12),
                    Image.asset('assets/nuevo-avatar-logo.png', height: 80),
                    const SizedBox(height: 24),
                    Text('Iniciar sesión',
                        style: Theme.of(context).textTheme.headlineMedium),
                    const SizedBox(height: 8),
                    const Text('Ingresa con tu correo institucional.'),
                    const SizedBox(height: 24),
                    TextField(
                        controller: _correo,
                        enabled: !_ocupado && !_cargandoCredenciales,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.username],
                        decoration: const InputDecoration(
                            labelText: 'Correo institucional',
                            border: OutlineInputBorder())),
                    const SizedBox(height: 16),
                    TextField(
                        controller: _contrasena,
                        enabled: !_ocupado && !_cargandoCredenciales,
                        obscureText: _ocultar,
                        autofillHints: const [AutofillHints.password],
                        onSubmitted: (_) => _ingresar(),
                        decoration: InputDecoration(
                            labelText: 'Contraseña',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                                onPressed: () =>
                                    setState(() => _ocultar = !_ocultar),
                                tooltip: _ocultar
                                    ? 'Mostrar contraseña'
                                    : 'Ocultar contraseña',
                                icon: Icon(_ocultar
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined)))),
                    CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Recordar correo y contraseña'),
                        subtitle: const Text('Se guardarán de forma segura en este dispositivo.'),
                        value: _recordar,
                        onChanged: _ocupado || _cargandoCredenciales
                            ? null
                            : (valor) => _cambiarRecordar(valor ?? false)),
                    if (_error != null || widget.sesion.aviso != null)
                      Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(_error ?? widget.sesion.aviso!,
                              style: TextStyle(
                                  color: Theme.of(context).colorScheme.error))),
                    FilledButton(
                        onPressed: _ocupado || _cargandoCredenciales ? null : _ingresar,
                        child: Text(_ocupado ? 'Ingresando…' : 'Ingresar')),
                  ]),
            ),
          ),
        ),
      ),
    );
  }
}
