import 'package:flutter/material.dart';

import 'mensajes.dart';
import 'sesion.dart';

class Expediente extends StatefulWidget {
  const Expediente({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<Expediente> createState() => _ExpedienteState();
}

class _ExpedienteState extends State<Expediente> {
  Map<String, dynamic>? _datos;
  List<Map<String, dynamic>> _provincias = [], _cantones = [], _distritos = [];
  final List<TextEditingController> _telefonos = [];
  final _otrasSenas = TextEditingController();
  int? _provincia, _canton, _distrito;
  int _revision = 0;
  bool _cargando = true,
      _cargandoDireccion = false,
      _editando = false,
      _guardando = false;
  String? _error, _errorDireccion;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _revision++;
    for (final telefono in _telefonos) {
      telefono.dispose();
    }
    _otrasSenas.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> _lista(dynamic valor) {
    if (valor is! List ||
        valor.any((elemento) => elemento is! Map<String, dynamic>)) {
      throw const ErrorSesion('El servicio devolvió una lista inválida.');
    }
    return valor.cast<Map<String, dynamic>>();
  }

  void _ponerFormulario(Map<String, dynamic> datos) {
    final anteriores = List<TextEditingController>.of(_telefonos);
    _telefonos.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final telefono in anteriores) {
        telefono.dispose();
      }
    });
    final lista = datos['telefonos'];
    if (lista is List) {
      for (final telefono in lista) {
        if (telefono is String)
          _telefonos.add(TextEditingController(text: telefono));
      }
    }
    if (_telefonos.isEmpty) _telefonos.add(TextEditingController());
    _otrasSenas.text = datos['otrasSenas']?.toString() ?? '';
    _provincia = datos['provinciaId'] as int?;
    _canton = datos['cantonId'] as int?;
    _distrito = datos['distritoId'] as int?;
  }

  Future<void> _cargar() async {
    final revision = ++_revision;
    setState(() {
      _cargando = true;
      _error = null;
      _errorDireccion = null;
    });
    try {
      final resultados = await Future.wait([
        widget.sesion.solicitarExpediente('/gateway/expediente/propio'),
        widget.sesion
            .solicitarExpediente('/gateway/carga/direccion/provincias'),
      ]);
      if (!mounted || revision != _revision) return;
      if (resultados[0] is! Map<String, dynamic>)
        throw const ErrorSesion('El expediente recibido no es válido.');
      final datos = resultados[0] as Map<String, dynamic>;
      final provincias = _lista(resultados[1]);
      setState(() {
        _datos = datos;
        _provincias = provincias;
        _ponerFormulario(datos);
        _cantones = [];
        _distritos = [];
        _editando = false;
        _cargando = false;
      });
      if (_provincia != null)
        await _cargarCantones(_provincia!, conservar: true);
    } on ErrorSesion catch (error) {
      if (mounted && revision == _revision)
        setState(() {
          _error = error.mensaje;
          _cargando = false;
        });
    } catch (_) {
      if (mounted && revision == _revision)
        setState(() {
          _error = 'No se pudo cargar tu expediente.';
          _cargando = false;
        });
    }
  }

  Future<void> _cargarCantones(int provincia, {bool conservar = false}) async {
    final revision = ++_revision;
    setState(() {
      _cargandoDireccion = true;
      _errorDireccion = null;
      _cantones = [];
      _distritos = [];
      if (!conservar) {
        _canton = null;
        _distrito = null;
      }
    });
    try {
      final cantones = _lista(await widget.sesion
          .solicitarExpediente('/gateway/carga/direccion/cantones/$provincia'));
      if (!mounted || revision != _revision) return;
      setState(() {
        _cantones = cantones;
        _cargandoDireccion = false;
      });
      if (conservar && _canton != null)
        await _cargarDistritos(provincia, _canton!, conservar: true);
    } on ErrorSesion catch (error) {
      if (mounted && revision == _revision)
        setState(() {
          _errorDireccion = error.mensaje;
          _cargandoDireccion = false;
        });
    } catch (_) {
      if (mounted && revision == _revision)
        setState(() {
          _errorDireccion = 'No se pudieron cargar los cantones.';
          _cargandoDireccion = false;
        });
    }
  }

  Future<void> _cargarDistritos(int provincia, int canton,
      {bool conservar = false}) async {
    final revision = ++_revision;
    setState(() {
      _cargandoDireccion = true;
      _errorDireccion = null;
      _distritos = [];
      if (!conservar) _distrito = null;
    });
    try {
      final distritos = _lista(await widget.sesion.solicitarExpediente(
          '/gateway/carga/direccion/distritos/$provincia/$canton'));
      if (!mounted || revision != _revision) return;
      setState(() {
        _distritos = distritos;
        _cargandoDireccion = false;
      });
    } on ErrorSesion catch (error) {
      if (mounted && revision == _revision)
        setState(() {
          _errorDireccion = error.mensaje;
          _cargandoDireccion = false;
        });
    } catch (_) {
      if (mounted && revision == _revision)
        setState(() {
          _errorDireccion = 'No se pudieron cargar los distritos.';
          _cargandoDireccion = false;
        });
    }
  }

  bool _contiene(List<Map<String, dynamic>> lista, String campo, int? id) =>
      id != null && lista.any((elemento) => elemento[campo] == id);

  String _nombre(List<Map<String, dynamic>> lista, String campo, int? id) {
    for (final elemento in lista) {
      if (elemento[campo] == id)
        return elemento['nombre']?.toString() ?? 'No disponible';
    }
    return 'No disponible';
  }

  Future<void> _guardar() async {
    if (_guardando || _cargandoDireccion) return;
    final telefonos =
        _telefonos.map((controlador) => controlador.text.trim()).toList();
    if (telefonos.isEmpty ||
        telefonos.any((telefono) => telefono.isEmpty) ||
        !_contiene(_provincias, 'provinciaId', _provincia) ||
        !_cantones.any((item) =>
            item['cantonId'] == _canton && item['provinciaId'] == _provincia) ||
        !_distritos.any((item) =>
            item['distritoId'] == _distrito && item['cantonId'] == _canton) ||
        _otrasSenas.text.trim().isEmpty) {
      mostrarMensaje(context, 'Completa los teléfonos y una dirección válida.');
      return;
    }
    final confirmado = await confirmarAccion(context,
        titulo: 'Confirmar cambios',
        mensaje: '¿Deseas guardar tus teléfonos y dirección?',
        textoConfirmar: 'Guardar');
    if (!mounted || !confirmado || _guardando) return;
    setState(() {
      _guardando = true;
      _error = null;
    });
    try {
      final actualizado = await widget.sesion
          .solicitarExpediente('/gateway/expediente/propio', cambios: {
        'telefonos': telefonos,
        'provinciaId': _provincia,
        'cantonId': _canton,
        'distritoId': _distrito,
        'otrasSenas': _otrasSenas.text.trim(),
      });
      if (!mounted) return;
      if (actualizado is! Map<String, dynamic>)
        throw const ErrorSesion('El servicio devolvió una respuesta inválida.');
      setState(() {
        _datos = actualizado;
        _ponerFormulario(actualizado);
        _editando = false;
      });
      mostrarMensaje(context, 'Tu expediente se guardó correctamente.');
    } on ErrorSesion catch (error) {
      if (mounted) setState(() => _error = error.mensaje);
    } catch (_) {
      if (mounted)
        setState(() => _error = 'No se pudieron guardar los cambios.');
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  Widget _lectura(String titulo, Object? valor) => ListTile(
        dense: true,
        title: Text(titulo),
        subtitle: Text(valor == null || valor.toString().isEmpty
            ? 'No disponible'
            : valor.toString()),
      );

  Widget _selector(
      String etiqueta,
      int? valor,
      List<Map<String, dynamic>> opciones,
      String clave,
      ValueChanged<int?>? cambiar) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<int>(
        key: ValueKey('$etiqueta:$valor:${opciones.length}'),
        initialValue: _contiene(opciones, clave, valor) ? valor : null,
        decoration: InputDecoration(
            labelText: etiqueta, border: const OutlineInputBorder()),
        items: opciones
            .where((elemento) => elemento[clave] is int)
            .map((elemento) => DropdownMenuItem<int>(
                  value: elemento[clave] as int,
                  child: Text(elemento['nombre']?.toString() ?? 'Sin nombre'),
                ))
            .toList(),
        onChanged: _guardando || _cargandoDireccion ? null : cambiar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_cargando) return const Center(child: CircularProgressIndicator());
    if (_datos == null)
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error ?? 'No se pudo cargar el expediente.'),
                  TextButton(
                      onPressed: _cargar, child: const Text('Reintentar'))
                ],
              )));
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Mi expediente', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      Card(
          child: Column(children: [
        _lectura('Nombre completo', _datos!['nombreCompleto']),
        _lectura('Correo institucional', _datos!['email']),
        _lectura('Tipo de identificación', _datos!['tipoIdentificacion']),
        _lectura('Identificación', _datos!['identificacion']),
        _lectura('Fecha de nacimiento', _datos!['fechaNacimiento']),
      ])),
      const SizedBox(height: 16),
      Text('Teléfonos y dirección',
          style: Theme.of(context).textTheme.titleLarge),
      if (!_editando) ...[
        _lectura('Teléfonos', (_datos!['telefonos'] as List?)?.join(', ')),
        _lectura('Provincia', _nombre(_provincias, 'provinciaId', _provincia)),
        _lectura('Cantón', _nombre(_cantones, 'cantonId', _canton)),
        _lectura('Distrito', _nombre(_distritos, 'distritoId', _distrito)),
        _lectura('Otras señas', _datos!['otrasSenas']),
        if (_errorDireccion != null)
          Text(_errorDireccion!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (_errorDireccion != null)
          TextButton(
              onPressed: _cargar, child: const Text('Reintentar dirección')),
        FilledButton(
            onPressed: _cargandoDireccion || _errorDireccion != null
                ? null
                : () => setState(() {
                      _editando = true;
                      _error = null;
                    }),
            child: const Text('Editar contacto y dirección')),
      ] else ...[
        const SizedBox(height: 12),
        for (var indice = 0; indice < _telefonos.length; indice++)
          Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                Expanded(
                    child: TextField(
                        controller: _telefonos[indice],
                        enabled: !_guardando,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                            labelText: 'Teléfono ${indice + 1}',
                            border: const OutlineInputBorder()))),
                IconButton(
                    tooltip: 'Quitar teléfono',
                    onPressed: _guardando || _telefonos.length == 1
                        ? null
                        : () {
                            final eliminado = _telefonos.removeAt(indice);
                            setState(() {});
                            WidgetsBinding.instance.addPostFrameCallback(
                                (_) => eliminado.dispose());
                          },
                    icon: const Icon(Icons.remove_circle_outline)),
              ])),
        TextButton.icon(
            onPressed: _guardando
                ? null
                : () => setState(() => _telefonos.add(TextEditingController())),
            icon: const Icon(Icons.add),
            label: const Text('Agregar teléfono')),
        _selector('Provincia', _provincia, _provincias, 'provinciaId', (valor) {
          if (valor == null) return;
          setState(() => _provincia = valor);
          _cargarCantones(valor);
        }),
        _selector('Cantón', _canton, _cantones, 'cantonId', (valor) {
          if (valor == null || _provincia == null) return;
          setState(() => _canton = valor);
          _cargarDistritos(_provincia!, valor);
        }),
        _selector('Distrito', _distrito, _distritos, 'distritoId',
            (valor) => setState(() => _distrito = valor)),
        if (_cargandoDireccion)
          const Padding(
              padding: EdgeInsets.all(8), child: Text('Cargando dirección…')),
        if (_errorDireccion != null) ...[
          Text(_errorDireccion!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(
              onPressed: () {
                if (_provincia != null && _canton != null) {
                  _cargarDistritos(_provincia!, _canton!);
                } else if (_provincia != null) {
                  _cargarCantones(_provincia!);
                }
              },
              child: const Text('Reintentar dirección'))
        ],
        TextField(
            controller: _otrasSenas,
            enabled: !_guardando,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Otras señas', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_error!,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error))),
        FilledButton(
            onPressed:
                _guardando || _cargandoDireccion || _errorDireccion != null
                    ? null
                    : _guardar,
            child: Text(_guardando ? 'Guardando…' : 'Guardar cambios')),
        TextButton(
            onPressed: _guardando ? null : _cargar,
            child: const Text('Cancelar')),
      ],
    ]);
  }
}
