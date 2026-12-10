import 'package:flutter/material.dart';

import '../../../core/presentation/mensajes.dart';
import '../../../core/sesion/sesion.dart';
import '../data/http_expediente_repository.dart';
import '../domain/contacto_expediente.dart';
import '../domain/datos_expediente.dart';
import '../domain/opcion_direccion.dart';
import 'expediente_controller.dart';

class Expediente extends StatefulWidget {
  const Expediente({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<Expediente> createState() => _ExpedienteState();
}

class _ExpedienteState extends State<Expediente> {
  late final ExpedienteController _controlador;
  final List<TextEditingController> _telefonos = [];
  final _otrasSenas = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controlador = ExpedienteController(
        () => HttpExpedienteRepository(widget.sesion));
    _controlador.addListener(_actualizar);
    _cargar();
  }

  void _actualizar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_actualizar);
    _controlador.dispose();
    for (final telefono in _telefonos) {
      telefono.dispose();
    }
    _otrasSenas.dispose();
    super.dispose();
  }

  void _ponerFormulario(DatosExpediente datos) {
    final anteriores = List<TextEditingController>.of(_telefonos);
    _telefonos.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final telefono in anteriores) {
        telefono.dispose();
      }
    });
    final lista = datos.telefonos;
    if (lista is List) {
      for (final telefono in lista) {
        if (telefono is String)
          _telefonos.add(TextEditingController(text: telefono));
      }
    }
    if (_telefonos.isEmpty) _telefonos.add(TextEditingController());
    _otrasSenas.text = datos.otrasSenas?.toString() ?? '';
    _controlador.provincia = datos.provinciaId;
    _controlador.canton = datos.cantonId;
    _controlador.distrito = datos.distritoId;
  }

  Future<void> _cargar() => _controlador.cargar(_ponerFormulario);

  Future<void> _guardar() async {
    if (_controlador.guardando || _controlador.cargandoDireccion) return;
    final telefonos =
        _telefonos.map((controlador) => controlador.text.trim()).toList();
    if (!_controlador.contactoValido(telefonos, _otrasSenas.text)) {
      mostrarMensaje(context, 'Completa los teléfonos y una dirección válida.');
      return;
    }
    final confirmado = await confirmarAccion(context,
        titulo: 'Confirmar cambios',
        mensaje: '¿Deseas guardar tus teléfonos y dirección?',
        textoConfirmar: 'Guardar');
    if (!mounted || !confirmado || _controlador.guardando) return;
    final contacto = ContactoExpediente(
      telefonos: telefonos,
      provinciaId: _controlador.provincia,
      cantonId: _controlador.canton,
      distritoId: _controlador.distrito,
      otrasSenas: _otrasSenas.text.trim(),
    );
    final guardado = await _controlador.guardar(contacto, _ponerFormulario);
    if (mounted && guardado) {
      mostrarMensaje(context, 'Tu expediente se guardó correctamente.');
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
      List<OpcionDireccion> opciones,
      String clave,
      ValueChanged<int?>? cambiar) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<int>(
        key: ValueKey('$etiqueta:$valor:${opciones.length}'),
        initialValue: _controlador.contiene(opciones, clave, valor) ? valor : null,
        decoration: InputDecoration(
            labelText: etiqueta, border: const OutlineInputBorder()),
        items: opciones
            .where((elemento) => elemento.valor(clave) is int)
            .map((elemento) => DropdownMenuItem<int>(
                  value: elemento.valor(clave) as int,
                  child: Text(elemento.nombre?.toString() ?? 'Sin nombre'),
                ))
            .toList(),
        onChanged: _controlador.guardando || _controlador.cargandoDireccion ? null : cambiar,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_controlador.cargando) return const Center(child: CircularProgressIndicator());
    if (_controlador.datos == null)
      return Center(
          child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_controlador.error ?? 'No se pudo cargar el expediente.'),
                  TextButton(
                      onPressed: _cargar, child: const Text('Reintentar'))
                ],
              )));
    return ListView(padding: const EdgeInsets.all(20), children: [
      Text('Mi expediente', style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 12),
      Card(
          child: Column(children: [
        _lectura('Nombre completo', _controlador.datos!.nombreCompleto),
        _lectura('Correo institucional', _controlador.datos!.email),
        _lectura('Tipo de identificación', _controlador.datos!.tipoIdentificacion),
        _lectura('Identificación', _controlador.datos!.identificacion),
        _lectura('Fecha de nacimiento', _controlador.datos!.fechaNacimiento),
      ])),
      const SizedBox(height: 16),
      Text('Teléfonos y dirección',
          style: Theme.of(context).textTheme.titleLarge),
      if (!_controlador.editando) ...[
        _lectura('Teléfonos', (_controlador.datos!.telefonos as List?)?.join(', ')),
        _lectura('Provincia', _controlador.nombre(_controlador.provincias, 'provinciaId', _controlador.provincia)),
        _lectura('Cantón', _controlador.nombre(_controlador.cantones, 'cantonId', _controlador.canton)),
        _lectura('Distrito', _controlador.nombre(_controlador.distritos, 'distritoId', _controlador.distrito)),
        _lectura('Otras señas', _controlador.datos!.otrasSenas),
        if (_controlador.errorDireccion != null)
          Text(_controlador.errorDireccion!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
        if (_controlador.errorDireccion != null)
          TextButton(
              onPressed: _cargar, child: const Text('Reintentar dirección')),
        FilledButton(
            onPressed: _controlador.cargandoDireccion || _controlador.errorDireccion != null
                ? null
                : () => _controlador.actualizar(() {
                      _controlador.editando = true;
                      _controlador.error = null;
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
                        enabled: !_controlador.guardando,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                            labelText: 'Teléfono ${indice + 1}',
                            border: const OutlineInputBorder()))),
                IconButton(
                    tooltip: 'Quitar teléfono',
                    onPressed: _controlador.guardando || _telefonos.length == 1
                        ? null
                        : () {
                            final eliminado = _telefonos.removeAt(indice);
                            _controlador.actualizar(() {});
                            WidgetsBinding.instance.addPostFrameCallback(
                                (_) => eliminado.dispose());
                          },
                    icon: const Icon(Icons.remove_circle_outline)),
              ])),
        TextButton.icon(
            onPressed: _controlador.guardando
                ? null
                : () => _controlador.actualizar(() => _telefonos.add(TextEditingController())),
            icon: const Icon(Icons.add),
            label: const Text('Agregar teléfono')),
        _selector('Provincia', _controlador.provincia, _controlador.provincias, 'provinciaId', (valor) {
          if (valor == null) return;
          _controlador.actualizar(() => _controlador.provincia = valor);
          _controlador.cargarCantones(valor);
        }),
        _selector('Cantón', _controlador.canton, _controlador.cantones, 'cantonId', (valor) {
          if (valor == null || _controlador.provincia == null) return;
          _controlador.actualizar(() => _controlador.canton = valor);
          _controlador.cargarDistritos(_controlador.provincia!, valor);
        }),
        _selector('Distrito', _controlador.distrito, _controlador.distritos, 'distritoId',
            (valor) => _controlador.actualizar(() => _controlador.distrito = valor)),
        if (_controlador.cargandoDireccion)
          const Padding(
              padding: EdgeInsets.all(8), child: Text('Cargando dirección…')),
        if (_controlador.errorDireccion != null) ...[
          Text(_controlador.errorDireccion!,
              style: TextStyle(color: Theme.of(context).colorScheme.error)),
          TextButton(
              onPressed: () {
                if (_controlador.provincia != null && _controlador.canton != null) {
                  _controlador.cargarDistritos(_controlador.provincia!, _controlador.canton!);
                } else if (_controlador.provincia != null) {
                  _controlador.cargarCantones(_controlador.provincia!);
                }
              },
              child: const Text('Reintentar dirección'))
        ],
        TextField(
            controller: _otrasSenas,
            enabled: !_controlador.guardando,
            maxLines: 3,
            decoration: const InputDecoration(
                labelText: 'Otras señas', border: OutlineInputBorder())),
        const SizedBox(height: 12),
        if (_controlador.error != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(_controlador.error!,
                  style:
                      TextStyle(color: Theme.of(context).colorScheme.error))),
        FilledButton(
            onPressed:
                _controlador.guardando || _controlador.cargandoDireccion || _controlador.errorDireccion != null
                    ? null
                    : _guardar,
            child: Text(_controlador.guardando ? 'Guardando…' : 'Guardar cambios')),
        TextButton(
            onPressed: _controlador.guardando ? null : _cargar,
            child: const Text('Cancelar')),
      ],
    ]);
  }
}
