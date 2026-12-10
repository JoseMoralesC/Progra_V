import 'package:flutter/foundation.dart';

import '../../../core/sesion/sesion.dart';
import '../domain/expediente_repository.dart';
import '../domain/contacto_expediente.dart';
import '../domain/datos_expediente.dart';
import '../domain/opcion_direccion.dart';

class ExpedienteController extends ChangeNotifier {
  ExpedienteController(this._crearRepositorio);

  final ExpedienteRepository Function() _crearRepositorio;
  ExpedienteRepository get repositorio => _crearRepositorio();

  DatosExpediente? datos;
  List<OpcionDireccion> provincias = [], cantones = [], distritos = [];
  int? provincia, canton, distrito;
  int revision = 0;
  bool _activo = true;
  bool cargando = true,
      cargandoDireccion = false,
      editando = false,
      guardando = false;
  String? error, errorDireccion;

  void actualizar(VoidCallback cambio) {
    cambio();
    notifyListeners();
  }

  List<OpcionDireccion> lista(dynamic valor) {
    if (valor is! List ||
        valor.any((elemento) => elemento is! Map<String, dynamic>)) {
      throw const ErrorSesion('El servicio devolvió una lista inválida.');
    }
    return valor.cast<Map<String, dynamic>>().map(OpcionDireccion.new).toList();
  }

  bool contiene(List<OpcionDireccion> lista, String campo, int? id) =>
      id != null && lista.any((elemento) => elemento.valor(campo) == id);

  String nombre(List<OpcionDireccion> lista, String campo, int? id) {
    for (final elemento in lista) {
      if (elemento.valor(campo) == id)
        return elemento.nombre?.toString() ?? 'No disponible';
    }
    return 'No disponible';
  }

  Future<void> cargar(void Function(DatosExpediente) ponerFormulario) async {
    final revision = ++this.revision;
    actualizar(() {
      cargando = true;
      error = null;
      errorDireccion = null;
    });
    try {
      final resultados = await Future.wait([
        repositorio.obtener(),
        repositorio.provincias(),
      ]);
      if (!_activo || revision != this.revision) return;
      if (resultados[0] is! Map<String, dynamic>)
        throw const ErrorSesion('El expediente recibido no es válido.');
      final datos = DatosExpediente(resultados[0] as Map<String, dynamic>);
      final provincias = lista(resultados[1]);
      actualizar(() {
        this.datos = datos;
        this.provincias = provincias;
        ponerFormulario(datos);
        cantones = [];
        distritos = [];
        editando = false;
        cargando = false;
      });
      if (provincia != null)
        await cargarCantones(provincia!, conservar: true);
    } on ErrorSesion catch (error) {
      if (_activo && revision == this.revision)
        actualizar(() {
          this.error = error.mensaje;
          cargando = false;
        });
    } catch (_) {
      if (_activo && revision == this.revision)
        actualizar(() {
          error = 'No se pudo cargar tu expediente.';
          cargando = false;
        });
    }
  }

  Future<void> cargarCantones(int provincia, {bool conservar = false}) async {
    final revision = ++this.revision;
    actualizar(() {
      cargandoDireccion = true;
      errorDireccion = null;
      cantones = [];
      distritos = [];
      if (!conservar) {
        canton = null;
        distrito = null;
      }
    });
    try {
      final cantones = lista(await repositorio.cantones(provincia));
      if (!_activo || revision != this.revision) return;
      actualizar(() {
        this.cantones = cantones;
        cargandoDireccion = false;
      });
      if (conservar && canton != null)
        await cargarDistritos(provincia, canton!, conservar: true);
    } on ErrorSesion catch (error) {
      if (_activo && revision == this.revision)
        actualizar(() {
          errorDireccion = error.mensaje;
          cargandoDireccion = false;
        });
    } catch (_) {
      if (_activo && revision == this.revision)
        actualizar(() {
          errorDireccion = 'No se pudieron cargar los cantones.';
          cargandoDireccion = false;
        });
    }
  }

  Future<void> cargarDistritos(int provincia, int canton,
      {bool conservar = false}) async {
    final revision = ++this.revision;
    actualizar(() {
      cargandoDireccion = true;
      errorDireccion = null;
      distritos = [];
      if (!conservar) distrito = null;
    });
    try {
      final distritos = lista(await repositorio.distritos(provincia, canton));
      if (!_activo || revision != this.revision) return;
      actualizar(() {
        this.distritos = distritos;
        cargandoDireccion = false;
      });
    } on ErrorSesion catch (error) {
      if (_activo && revision == this.revision)
        actualizar(() {
          errorDireccion = error.mensaje;
          cargandoDireccion = false;
        });
    } catch (_) {
      if (_activo && revision == this.revision)
        actualizar(() {
          errorDireccion = 'No se pudieron cargar los distritos.';
          cargandoDireccion = false;
        });
    }
  }

  bool contactoValido(List<String> telefonos, String otrasSenas) =>
      telefonos.isNotEmpty &&
      telefonos.every((telefono) => telefono.isNotEmpty) &&
      contiene(provincias, 'provinciaId', provincia) &&
      cantones.any((item) =>
          item.valor('cantonId') == canton && item.valor('provinciaId') == provincia) &&
      distritos.any((item) =>
          item.valor('distritoId') == distrito && item.valor('cantonId') == canton) &&
      otrasSenas.trim().isNotEmpty;

  Future<bool> guardar(ContactoExpediente contacto,
      void Function(DatosExpediente) ponerFormulario) async {
    actualizar(() {
      guardando = true;
      error = null;
    });
    try {
      final actualizado = await repositorio.guardar(contacto.toJson());
      if (!_activo) return false;
      if (actualizado is! Map<String, dynamic>) {
        throw const ErrorSesion('El servicio devolvió una respuesta inválida.');
      }
      actualizar(() {
        datos = DatosExpediente(actualizado);
        ponerFormulario(datos!);
        editando = false;
      });
      return true;
    } on ErrorSesion catch (fallo) {
      if (_activo) actualizar(() => error = fallo.mensaje);
    } catch (_) {
      if (_activo) actualizar(() => error = 'No se pudieron guardar los cambios.');
    } finally {
      if (_activo) actualizar(() => guardando = false);
    }
    return false;
  }

  @override
  void dispose() {
    _activo = false;
    revision++;
    super.dispose();
  }

}
