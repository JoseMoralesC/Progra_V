# Configuración de la aplicación móvil

La aplicación recibe su configuración al compilarse mediante `--dart-define`.
Desde esta carpeta, para ejecutar en el emulador de Android con el gateway local
en el puerto 5080:

```powershell
flutter run
```

En modo debug, `GATEWAY_URL` usa por defecto `http://10.0.2.2:5080`;
`10.0.2.2` apunta al localhost del equipo desde el emulador de Android.
Para otro dispositivo o servidor, indica una dirección accesible desde él:

```powershell
flutter run --dart-define=GATEWAY_URL=http://192.168.1.10:5080
```

Sustituye esa dirección de ejemplo por la correspondiente a tu red. HTTP solo
se permite en modo debug y puede requerir configuración de red de la plataforma.

Para generar una versión de producción, indica la URL HTTPS real del gateway:

```powershell
flutter build apk --release --dart-define=GATEWAY_URL=https://api.ejemplo.com
```

Fuera del modo debug no hay una URL predeterminada: si falta `GATEWAY_URL`, la
aplicación informa el error al intentar usar el servicio. También rechaza URLs
que no sean HTTPS. Esto aplica igualmente al modo profile.

Opcionalmente, `--dart-define=DOMINIO_ESTUDIANTE=ejemplo.com` cambia el dominio
de correo aceptado por la aplicación; su valor predeterminado es `cuc.cr`.
El `.env` de la raíz del repositorio no se carga automáticamente en Flutter.
Los valores de `--dart-define` forman parte de la aplicación compilada y no son
apropiados para secretos como contraseñas o claves privadas. Si cambian, hay que
volver a compilar la aplicación.
