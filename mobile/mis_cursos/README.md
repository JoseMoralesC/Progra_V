# MOB6 · Mis cursos

El módulo Flutter consulta las matrículas del período actual y muestra el detalle
del grupo, profesor y horario. Desde ese detalle se abren las notas de la
matrícula y los intentos propios del mismo curso.

## Integración

Agrega el paquete `nuevo_avatar_mis_cursos` como dependencia por ruta desde el
`pubspec.yaml` de la app móvil. La ruta apunta a `movil/mis_cursos` en el repositorio.
Activa `uses-material-design: true` en la sección `flutter` del `pubspec.yaml`
de la app para incluir la fuente de los iconos Material. En la navegación de
estudiante, monta la pantalla con un cliente por sesión:

```dart
import 'package:nuevo_avatar_mis_cursos/mis_cursos.dart';

final api = MisCursosApi(
  gateway: origenGateway,
  getAutorizado: sesion.getAutorizado,
);

final pantalla = MisCursosPage(api: api);
```

`origenGateway` es un `Uri` con el origen del gateway. `getAutorizado` recibe
un `Uri`, adjunta el Bearer de la cuenta autenticada y devuelve
`Future<http.Response>`. La app anfitriona gestiona la renovación del token y
crea un cliente nuevo al cambiar de cuenta.

El gateway deriva la identidad del token. El parámetro `periodoActual=true`
restringe el listado a períodos vigentes según el calendario del servicio.
Los GET de matrícula, notas e historial reutilizan la bitácora de sus servicios.
