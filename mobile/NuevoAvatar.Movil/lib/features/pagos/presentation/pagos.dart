import 'package:flutter/material.dart';

import '../../../core/sesion/sesion.dart';
import '../data/sesion_finanzas_repository.dart';
import '../domain/finanzas.dart';
import 'pagos_controller.dart';

String _texto(Object? valor) => valor?.toString().trim().isNotEmpty == true
    ? valor.toString()
    : 'No disponible';

String _monto(Object? valor) {
  final numero = valor is num ? valor : num.tryParse(valor?.toString() ?? '');
  return numero == null ? 'No disponible' : '₡${numero.toStringAsFixed(2)}';
}

String _fecha(Object? valor) {
  final fecha = DateTime.tryParse(valor?.toString() ?? '');
  if (fecha == null) return 'No disponible';
  return '${fecha.day.toString().padLeft(2, '0')}/${fecha.month.toString().padLeft(2, '0')}/${fecha.year}';
}

String _conciliacion(Pago pago) {
  if (pago['estadoConciliacion'] == 'SINCRONIZADO') return 'Sincronizado';
  if (pago['estadoConciliacion'] == 'RECUPERACION_PENDIENTE') {
    if (pago['tipoOperacionPendiente'] == 'PAGO') return 'Aplicación pendiente';
    if (pago['tipoOperacionPendiente'] == 'REVERSO') return 'Reverso pendiente';
    return 'Actualización pendiente';
  }
  return _texto(pago['estadoConciliacion']);
}

class PagosPage extends StatefulWidget {
  const PagosPage({super.key, required this.sesion});
  final Sesion sesion;

  @override
  State<PagosPage> createState() => _PagosPageState();
}

class _PagosPageState extends State<PagosPage> {
  late final PagosController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = PagosController(() => SesionFinanzasRepository(widget.sesion));
    _controlador.addListener(_refrescar);
  }

  void _refrescar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_refrescar);
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => FutureBuilder<List<Factura>>(
    future: _controlador.facturas,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        return _ErrorConsulta(onRetry: _controlador.actualizar);
      }
      final facturas = snapshot.data ?? [];
      return RefreshIndicator(
        onRefresh: _controlador.actualizar,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Mis facturas y pagos',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (facturas.isEmpty)
              const Text('No tienes facturas registradas.')
            else
              for (final factura in facturas)
                Card(
                  child: ListTile(
                    title: Text('Factura #${_texto(factura['id'])}'),
                    subtitle: Text(
                      'Periodo ${_texto(factura['periodoId'])} · ${_texto(factura['estado'])}\n${_fecha(factura['fechaFactura'])} · ${_monto(factura['total'])}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: factura['id'] is int && factura['id'] > 0
                        ? () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => _DetalleFactura(
                                sesion: widget.sesion,
                                id: factura['id'] as int,
                              ),
                            ),
                          )
                        : null,
                  ),
                ),
          ],
        ),
      );
    },
  );
}

class _DetalleFactura extends StatefulWidget {
  const _DetalleFactura({required this.sesion, required this.id});
  final Sesion sesion;
  final int id;

  @override
  State<_DetalleFactura> createState() => _DetalleFacturaState();
}

class _DetalleFacturaState extends State<_DetalleFactura> {
  late final DetalleFacturaController _controlador;

  @override
  void initState() {
    super.initState();
    _controlador = DetalleFacturaController(
        () => SesionFinanzasRepository(widget.sesion), widget.id);
    _controlador.addListener(_refrescar);
  }

  void _refrescar() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controlador.removeListener(_refrescar);
    _controlador.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Factura #${widget.id}')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        FutureBuilder<Factura>(
          future: _controlador.factura,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError || !snapshot.hasData) {
              return _ErrorConsulta(
                onRetry: _controlador.actualizarFactura,
              );
            }
            final factura = snapshot.data!;
            final detalles = factura['detalles'];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Detalle de factura',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                _Dato('Periodo', _texto(factura['periodoId'])),
                _Dato('Fecha', _fecha(factura['fechaFactura'])),
                _Dato('Estado de factura', _texto(factura['estado'])),
                const SizedBox(height: 12),
                Text(
                  'Conceptos',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (detalles is List && detalles.isNotEmpty)
                  ...detalles.whereType<Map>().map(
                    (detalle) => _Dato(
                      _texto(detalle['descripcion']),
                      _monto(detalle['monto']),
                    ),
                  )
                else
                  const Text('No hay conceptos registrados.'),
                _Dato('Subtotal', _monto(factura['subtotal'])),
                _Dato('Impuesto', _monto(factura['impuesto'])),
                _Dato('Total', _monto(factura['total'])),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Text('Pagos vinculados', style: Theme.of(context).textTheme.titleLarge),
        FutureBuilder<List<Pago>>(
          future: _controlador.pagos,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done)
              return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError)
              return _ErrorConsulta(
                onRetry: _controlador.actualizarPagos,
              );
            final pagos = snapshot.data ?? [];
            if (pagos.isEmpty)
              return const Text('No hay pagos registrados para esta factura.');
            return Column(
              children: [
                for (final pago in pagos)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Pago #${_texto(pago['id'])}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          _Dato('Fecha', _fecha(pago['fechaPago'])),
                          _Dato('Monto', _monto(pago['monto'])),
                          _Dato(
                            'Estado de pago',
                            pago['estado'] == 'ANULADO'
                                ? 'Anulado (reversado)'
                                : _texto(pago['estado']),
                          ),
                          _Dato('Conciliación', _conciliacion(pago)),
                          if (pago['motivoReversion'] != null)
                            _Dato(
                              'Motivo de reverso',
                              _texto(pago['motivoReversion']),
                            ),
                        ],
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _Dato extends StatelessWidget {
  const _Dato(this.titulo, this.valor);
  final String titulo;
  final String valor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Text('$titulo: $valor'),
  );
}

class _ErrorConsulta extends StatelessWidget {
  const _ErrorConsulta({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      const Text('No se pudo consultar la información. Inténtalo nuevamente.'),
      TextButton(onPressed: onRetry, child: const Text('Reintentar')),
    ],
  );
}
