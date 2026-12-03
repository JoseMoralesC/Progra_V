# Guía de defensa oral — Nuevo Avatar, Programación V

**Persona:** 3 — Alejandro
**Rama revisada:** alejandro
**Historias:** ADM1, ADM24, WEB1, WEB2 y WEB4

> La guía distingue evidencia estática, antecedentes de auditoría y verificación funcional. En esta revisión no se ejecutaron pruebas ni builds. No presentes como verificado personalmente aquello que solo consta en una auditoría anterior.

## 1. Fuentes y límites

- Backlog: docs/segundo_avance/planificacion/backlog.md
- Requerimientos estudiantiles: docs/segundo_avance/requerimientos/web-estudiantes.md
- Política ADM24: docs/segundo_avance/requerimientos/politica-contrasena-adm24.md
- Auditoría 6: docs/segundo_avance/auditoria/auditoria_avance6.md
- Pendientes: docs/segundo_avance/auditoria/pendientes_auditoria6.md
- Requerimientos administrativos: docs/segundo_avance/requerimientos/Proyecto Nuevo Avatar V2 (1).pdf

La auditoría 6 registró ADM1 90 %, ADM24 90 %, WEB1 75 %, WEB2 95 % y WEB4 75 %. Son cifras de esa revisión, no certificaciones ni resultado de QA ejecutado para esta guía. El PDF es fuente formal, pero no se extrajo su texto completo en esta revisión; consulta el PDF antes de citar literalmente criterios oficiales. La especificación WEB indica que se elaboró a partir de aclaraciones del profesor y no debe presentarse como redacción literal aprobada individualmente.

## 2. Estado comparativo

| Historia | Implementado visible en código | Pendiente o límite |
|---|---|---|
| ADM1 | Layout compartido, navegación por rol/módulo, rutas protegidas, tema, notificaciones y auditoría de navegación/error UI. | Estado activo ambiguo en rutas estudiante; usuario oculto en móvil; footer desactivado en perfil/expediente, según auditoría y lectura estática. |
| ADM24 | Perfil, edición de nombre, contraseña con política dinámica, BCrypt, registro de estado anterior/actual y logout entre pestañas. | UI estudiantil muestra edición de correo, pero backend no persiste; parámetros dependen del entorno; logout no revoca otros dispositivos. |
| WEB1 | Consulta propia de expediente y prematrículas, en flujos independientes. | El JSX no presenta disponibilidad/ausencia/error del expediente ni cantidad/estado vacío de solicitudes. |
| WEB2 | Consulta/actualización propia, campos limitados, catálogos encadenados, confirmación y validación backend. | Requiere QA con cuenta cuyo vínculo sea correcto y datos reales disponibles. |
| WEB4 | CRUD propio, confirmación, validación curso/carrera/nivel/período y paginación local. | Falta prevención de duplicados entre solicitudes/concurrencia; paginación fija 10 y no usa TAMPAG según auditoría 6. |

## 3. Arquitectura

### Evidencia en el repositorio

- Frontend React/Vite: NuevoAvatar.Estudiante.React, con rutas, AuthContext, API central, páginas y componentes comunes.
- Gateway ASP.NET Core Minimal API: NuevoAvatar.Gateway. GatewayApplication compone la app; CatalogoRutas declara rutas y destinos; se registra el forwarder YARP.
- Servicios Java Spring Boot: Autenticación, Usuario, Expediente y Prematrícula, con Controller, Service y Repository.
- Persistencia SQL Server; repositorios Java inspeccionados usan JdbcTemplate y consultas parametrizadas.
- Integración interna entre servicios y Bitácora. tools/servicios.json registra servicios y bases por servicio; no expongas credenciales en defensa.

### Diagrama

    Navegador
       │
       ▼
    React + React Router
       │ api.js + Bearer gestionado en AuthContext
       ▼
    Gateway ASP.NET Core / YARP
       ├─ valida sesión con Autenticación
       ├─ aplica rol y permiso de módulo
       └─ enruta por CatalogoRutas
            ├─ Usuario ─────── SQL Server
            ├─ Expediente ──── SQL Server
            ├─ Prematrícula ─ SQL Server
            ├─ Dirección ──── catálogos territoriales
            ├─ Parámetro ──── política institucional
            └─ Bitácora ───── auditoría

### Recorrido de una petición

1. La página llama una función de NuevoAvatar.Estudiante.React/src/services/api.js, no una URL directa del microservicio.
2. AuthContext.authorizedFetch administra token y renovación.
3. Gateway recibe Bearer; SeguridadGateway valida contra Autenticación y aplica rol/módulo.
4. CatalogoRutas determina destino público→interno y servicio.
5. Controller maneja HTTP; Service aplica reglas y coordina dependencias.
6. Repository consulta o persiste SQL Server mediante consultas parametrizadas en los casos revisados.
7. La respuesta vuelve por Gateway; React actualiza estado y presenta resultado/error.

No todas las operaciones llaman todos los servicios; explica el flujo específico que demuestras.

## 4. API Gateway — prioridad

Archivos principales:

- NuevoAvatar.Gateway/GatewayApplication.cs
- NuevoAvatar.Gateway/CatalogoRutas.cs
- NuevoAvatar.Gateway/Gateway.Seguridad/SeguridadGateway.cs
- NuevoAvatar.Gateway/TransformacionRuta.cs
- NuevoAvatar.Gateway/AuditoriaInterfaz.cs

CatalogoRutas declara patrón externo, ruta interna, servicio/puerto, verbos, roles y módulo. GatewayApplication recorre los descriptores, obtiene destino, configura transformación y llama IHttpForwarder. Si el forwarder informa error de transporte, devuelve 502 “Servicio destino no disponible”. Si recibió respuesta HTTP del servicio, es distinto del fallo de transporte. Puerto abierto no prueba endpoint, base ni dependencias.

| Ruta real | Verbo | Destino/protección | Archivos |
|---|---|---|---|
| /gateway/expediente/propio | GET | /expediente/propio, Expediente puerto 8084, ESTUDIANTE | CatalogoRutas.cs; api.js obtenerExpedientePropio; ExpedienteController |
| /gateway/expediente/propio | PUT | Expediente, ESTUDIANTE | CatalogoRutas.cs; api.js actualizarExpedientePropio; ExpedienteService |
| /gateway/mat/prematricula/propio | GET | /prematricula/propio, Prematrícula puerto 8089, ESTUDIANTE | CatalogoRutas.cs; api.js obtenerPrematriculasPropias; PrematriculaController |
| /gateway/perfil | GET/PUT | Usuario puerto 8082; actualización de nombre propio | CatalogoRutas.cs; api.js obtenerPerfil/actualizarPerfil |
| /gateway/perfil/contrasena | PUT | Usuario puerto 8082 | CatalogoRutas.cs; api.js cambiarContrasenaPropia |

React puede ocultar opciones, pero eso es UX. SeguridadGateway y cada microservicio deben autorizar porque una API se puede invocar fuera de la interfaz. Llamar desde el navegador directo a un puerto de servicio evita la entrada pública/autorizada del Gateway; React debe usar /gateway. GatewayApplication responde 502 ante error de transporte; un error HTTP del servicio es distinto.

## 5. React: sesión, router y hooks

**src/context/AuthContext.jsx** centraliza login, restauración, renovación, logout, estado, authorizedFetch y métodos de perfil. identidad(accessToken) consulta /gateway/auth/sesion, comprueba nombre/rol y obtiene menú con /gateway/menu. Tokens en sessionStorage. Logout publica un epoch no secreto en localStorage para pestañas mismo origen; no propaga tokens.

**src/services/api.js** define request, ApiError, operaciones API y crearClienteAutenticado. Solicitudes no-store, credentials omit; mapea errores; cliente autenticado limita paths a /gateway y agrega Bearer.

**src/routes/AppRoutes.jsx** organiza ProtectedRoute, AdminRoleGate y rutas. La rama administrativa agrega rol/módulo. Gateway sigue siendo la barrera de servidor.

Hooks observables:

- useState: datos/estado UI.
- useEffect: carga y limpieza.
- useCallback: callbacks usados por efectos.
- useMemo: valores derivados como cursos/página.
- useRef: marcas mutables/IDs de solicitudes sin render.

Ejemplos: InicioEstudiante usa estados por consulta, efecto y request IDs; Prematricula memoiza cursos/página; Expediente separa estados de catálogos.

## 6. ADM1 — plantilla y navegación

Backlog resume el propósito como plantilla reutilizable, consistencia y navegación por rol. Contrasta redacción oficial en el PDF.

Archivos:

- NuevoAvatar.Estudiante.React/src/layouts/MainLayout.jsx: sidebar, header, contenido, footer, tema y responsive.
- src/components/Sidebar/Sidebar.jsx: NavLink, permisos y estado activo.
- src/components/Header/Header.jsx: encabezado, breadcrumb, usuario, tema y salida.
- src/components/StudentLayout/StudentLayout.jsx: navegación estudiante.
- src/routes/AppRoutes.jsx: rutas, gates y AuditoriaInterfaz.
- src/styles/portal.css: temas/responsive.
- GatewayApplication.cs, CatalogoRutas.cs, AuditoriaInterfaz.cs.

AuthContext obtiene rol/menú. ProtectedRoute exige sesión; administración agrega gate rol/módulo. AppRoutes registra navegación crítica y error UI vía Gateway.

Pendientes reconocidos:

1. Sidebar aplica end a /inicio, pero rutas bajo /estudiante pueden dejar activos simultáneamente Inicio y otra página.
2. portal.css oculta .user-info en ancho <=600px; nombre/rol no aparecen a 390px.
3. StudentLayout deshabilita footer para /estudiante/perfil y /estudiante/expediente.
4. Tener CSS responsive no equivale a validación visual manual.

Respuesta breve: “ADM1 comparte layout y navegación. React protege por experiencia de usuario, Gateway vuelve a autorizar. Quedan detalles de estado activo y presentación móvil/footer por cerrar y probar.”

## 7. ADM24 — perfil y contraseña

Propósito del backlog: consultar perfil/cambiar contraseña, política parametrizable y cierre de sesiones del cliente.

Archivos: src/pages/Estudiante/Perfil.jsx; src/context/AuthContext.jsx (cargarPerfilPropio, actualizarNombrePerfil, cambiarContrasena, cargarPoliticaContrasena, logout); src/services/api.js; NuevoAvatar.Gateway/CatalogoRutas.cs; backend NuevoAvatar.Usuario/.../UsuarioController.java y UsuarioService.java, validador, PasswordEncoder, integración Parámetro y Bitácora.

    GET /gateway/perfil
    PUT /gateway/perfil  { "nombre": "..." }
    GET /gateway/perfil/politica-contrasena
    PUT /gateway/perfil/contrasena
       { "contrasenaActual": "...", "contrasenaNueva": "..." }

Servidor deriva identidad del token validado; cliente no selecciona usuario libremente.

Política documentada: mínimo 8, máximo 30, al menos mayúscula y número; no exige minúscula/símbolo. BCrypt impone máximo técnico 72 bytes UTF-8, no regla institucional. PASSMIN, PASSMAX, PASSMAY, PASSNUM son identificadores de parámetros. Usuario valida definitivamente; React ofrece feedback. Parámetros faltantes/inválidos o indisponibilidad deben producir error claro, sin fallback fijo.

El cambio de nombre registra estado anterior/actual sin secretos. Contraseña guarda hash BCrypt y Bitácora no debe guardar contraseña/hash. Logout limpia local y sincroniza pestañas mismo origen, no revoca otros dispositivos.

Límites:

- Auditoría 6 indica que la variante estudiante muestra edición de correo, pero backend no persiste ese cambio. Perfil.jsx guardarCorreo no debe presentarse como funcional.
- Política depende de los registros del ambiente; esta revisión no consultó base ni repitió cambio manual.
- Auditoría 6 señala pruebas Java unitarias desactualizadas; no es QA nuevo de esta revisión.

Frase: “React informa; Usuario valida y es autoridad, aplica BCrypt, persiste el hash y espera auditoría sin secretos. La política nueva aplica al cambio, no invalida contraseñas previas al login.”

## 8. WEB1 — Inicio estudiante

web-estudiantes.md describe saludo, estado real expediente/prematrículas, enlaces WEB2/WEB4, aviso de vínculo ausente/canal configurable, bloqueo de no estudiantes, sesión vencida, errores y auditoría.

**src/pages/Estudiante/InicioEstudiante.jsx** usa useAuth y llama obtenerExpedientePropio/obtenerPrematriculasPropias. Estados separados, errores y request IDs evitan respuestas obsoletas. **api.js** usa /gateway/expediente/propio y /gateway/mat/prematricula/propio. **AppRoutes.jsx** registra /estudiante protegida.

Defecto concreto: mantiene status, count y error, pero JSX muestra bienvenida/tarjetas/enlaces, no disponibilidad, ausencia/error ni cantidad/estado vacío. Consulta no completa renderizado. No marques WEB1 completa.

Frase: “Las cargas están separadas y son propias; me falta mostrar sus estados y conteo en JSX.”

## 9. WEB2 — Mi expediente

web-estudiantes.md: leer solo expediente propio; identidad/nombre/correo/fecha nacimiento solo lectura; editar teléfonos/dirección; encadenar territorio; validar backend; confirmar/persistir/cancelar; rechazar campos protegidos/ajenos; auditar.

**Frontend:** src/pages/Estudiante/Expediente.jsx carga expediente/provincias independientemente; cada catálogo tiene carga/error/reintento; cambio de provincia limpia cantón/distrito y cambio de cantón limpia distrito; guardas de vigencia evitan respuestas antiguas. Campos personales readonly; editar teléfonos, territorio y otras señas; modal antes del PUT. api.js arma payload limitado.

**Backend:**

- NuevoAvatar.Expediente/src/main/java/.../ExpedienteController.java: endpoints propios y allowlist.
- ExpedienteService.java: resuelve sesión desde token, compara identidad/interceptor, rol ESTUDIANTE, vínculo único; valida dirección con servicio territorial y audita.
- ExpedienteRepository.java: consulta vínculo/persiste con SQL parametrizado; teléfonos en flujo transaccional.
- SeguridadClient.java y AutorizacionInterceptor.java: control identidad/sesión.

Gateway: GET/PUT /gateway/expediente/propio; catálogos /gateway/mat/provincias, /cantones/{provinciaId}, /distritos/{provinciaId}/{cantonId} según api.js.

Frase: “No se envía identificación seleccionable. Servicio obtiene sesión, exige rol/vínculo único y repository restringe operación a esa identidad; readonly visual no es seguridad.”

Límite: requiere vínculo correcto y servicios reales. Auditoría 6 reportó una cuenta QA sin vínculo coincidente; no declares esa cuenta PASS sin verificar datos de prueba.

## 10. WEB4 — Mi prematrícula

web-estudiantes.md contempla CRUD propio, cursos primer nivel de carrera, período futuro, curso/carrera coherente, evitar duplicados, bitácora y confirmación de cancelación.

**Frontend:** src/pages/Estudiante/Prematricula.jsx obtiene opciones/solicitudes propias, filtra carrera, crea/edita/cancela, no solicita identidad y usa ConfirmarEliminacion antes de DELETE. Paginación del arreglo con SOLICITUDES_POR_PAGINA=10 y useMemo.

**Backend:**

- NuevoAvatar.Prematricula/src/main/java/.../PrematriculaController.java: rutas administrativas y /prematricula/propio, /propio/{id}, /propio/opciones; restringe propiedades del JSON.
- PrematriculaService.identidadEstudiante valida sesión/rol y deriva identificación; editar/cancelar filtra ID+identidad.
- PrematriculaService.validar coordina validación al crear/actualizar.
- PrematriculaRepository.obtenerCurso consulta curso/carrera y nivel.
- PrematriculaValidador.validar comprueba carrera, nivel 1, cursos repetidos dentro de solicitud y período futuro.
- Servicio integra Bitácora.

Pendientes:

1. No se comprueba duplicado entre solicitudes distintas para la combinación estudiante/curso/período ni hay garantía visible frente a concurrencia. Un SELECT previo tiene condición de carrera.
2. Página fija en 10. Auditoría 6 dice TAMPAG debería controlarlo (máximo esperado 15), pero React no lo consume. Paginación local y carga arreglo completo.

Frase: “Servidor valida curso/carrera, nivel, período y propiedad. Falta la duplicidad entre solicitudes con garantía atómica; paginación sigue fija.”

## 11. SOLID: ejemplos y límites

| Principio | Significado | Evidencia razonable | Respuesta breve |
|---|---|---|---|
| S — Responsabilidad única | Una unidad tiene razón principal de cambio. | PrematriculaController HTTP; PrematriculaService negocio; PrematriculaRepository datos. | “Separamos transporte, negocio y persistencia.” |
| O — Abierto/cerrado | Extensible sin modificar estable. | No se encontró ejemplo contundente para afirmar cumplimiento completo. | “No afirmo O completa sin evidencia.” |
| L — Sustitución de Liskov | Implementación sustituye abstracción respetando contrato. | No se identificó jerarquía clara en este alcance. | “No tengo evidencia suficiente de Liskov.” |
| I — Segregación de interfaces | Consumidor depende de lo necesario. | DTOs acotan payload, pero no prueban interfaces pequeñas por sí solos. | “Hay contratos acotados; no afirmo I completa.” |
| D — Inversión de dependencias | Alto nivel recibe colaboradores, no construye detalles. | Constructores de services/repositorios y DI de Spring; algunos tipos concretos. | “Hay inyección por constructor, no todo depende de interfaces.” |

No afirmes automáticamente cumplimiento de los cinco principios; di qué evidencia tienes.

## 12. Inyección de dependencias y SQL

DI: una clase declara colaboradores y el contenedor los entrega, en vez de construir el grafo dentro de cada método.

- Spring registra Controller/Service/Repository/componentes. PrematriculaService recibe dependencias por constructor; PrematriculaRepository recibe JdbcTemplate y DatosRemotos.
- GatewayApplication registra clientes HTTP, forwarder y HttpMessageInvoker; handlers reciben IHttpClientFactory/IHttpForwarder.
- Singleton: instancia por contenedor; Scoped: por solicitud/scope ASP.NET; Transient: nueva resolución.
- No atribuyas lifetime concreto sin comprobar anotación/configuración. Spring suele usar singleton por defecto, salvo override.
- Fábrica de conexiones abstrae apertura/configuración/pooling. Evidencia revisada en Java es JdbcTemplate; no inventes fábrica propia por servicio.
- JdbcTemplate separa parámetros del SQL y reduce inyección. DI facilita reemplazo, visibilidad de dependencias y menor acoplamiento de creación; mocks no prueban integración real.

## 13. Bitácora

- Login/sesión se audita desde middleware de Autenticación, no mediante duplicación React.
- AppRoutes tiene AuditoriaInterfaz para navegación crítica/error UI; envía tipo/ruta a POST /gateway/auditoria/interfaz.
- Gateway valida sesión, limita ruta/tipo y deriva identidad; reenvía a Bitácora.
- Evento guardado no implica aparecer en cada consulta: el Dashboard puede filtrar categorías.
- Consulta administrativa general requiere ADM23 según ruta. No cambies permisos desde React.

Archivos: React src/routes/AppRoutes.jsx y src/services/api.js; Gateway AuditoriaInterfaz.cs/GatewayApplication.cs; middleware Autenticación y Bitácora.

## 14. Guion de demostración

Prepara ambiente y cuentas QA autorizadas. Esta revisión no ejecutó QA.

1. ADM1: mostrar rol, navegación y ancho reducido; separar gate UI de servidor.
2. ADM24: mostrar perfil/política; modificar solo QA. Si falta parámetro, reportar dependencia, no usar mock.
3. WEB1: mostrar enlaces y reconocer que estado/conteo no aparece todavía.
4. WEB2: cuenta con vínculo válido; mostrar readonly, campos editables, cancelar y persistir en QA.
5. WEB4: lista, confirmación, paginación y validaciones; no afirmar protección de duplicados.
6. PASS requiere request/respuesta Gateway, UI, logs sin secretos y persistencia cuando aplique.

## 15. Treinta preguntas probables

| # | Pregunta | Respuesta técnica / versión corta | Archivo y ejemplo |
|---:|---|---|---|
| 1 | ¿Qué arquitectura usan? | React, Gateway ASP.NET Core, microservicios Java/.NET y SQL Server. “React consume Gateway y este enruta.” | GatewayApplication.cs; CatalogoRutas.cs; expediente propio. |
| 2 | ¿Para qué Gateway? | Entrada común, acceso y ruteo. “Verifica y enruta.” | SeguridadGateway.cs. |
| 3 | ¿Cómo elige servicio? | Descriptor externo/interno, servicio, verbos y permisos. “El catálogo determina destino.” | CatalogoRutas.cs. |
| 4 | ¿Qué pasa si servicio no responde? | Error de transporte da 502; HTTP upstream se distingue. | GatewayApplication.cs. |
| 5 | ¿React hace seguridad? | No, UI es UX, servidor autoriza. | AppRoutes.jsx y SeguridadGateway.cs. |
| 6 | ¿Qué centraliza AuthContext? | Login, sesión, refresh, authorizedFetch, logout/perfil. | AuthContext.jsx. |
| 7 | ¿Qué hace authorizedFetch? | Coordina Bearer/refresh; página no pide token manual. | AuthContext.jsx. |
| 8 | ¿Dónde hay tokens? | sessionStorage; localStorage solo señal logout. | AuthContext.jsx. |
| 9 | ¿Logout cierra dispositivos? | No; sincroniza pestañas mismo origen. | AuthContext.jsx. |
| 10 | ¿Cómo se protege ruta? | ProtectedRoute, gate rol/módulo y Gateway. | AppRoutes.jsx. |
| 11 | ¿Qué hooks usa Inicio? | Estados, efecto, callbacks y refs para cargas. | InicioEstudiante.jsx. |
| 12 | ¿WEB1 usa mocks? | Código llama endpoints; sin ejecución no confirmo disponibilidad. | InicioEstudiante.jsx; api.js. |
| 13 | ¿Qué falta WEB1? | Status/count no se renderizan. | InicioEstudiante.jsx. |
| 14 | ¿Cómo limita WEB2 campos? | Allowlist UI/API/controller y sesión en service. | Expediente.jsx/controller/service. |
| 15 | ¿Qué es vínculo único? | Asociación inequívoca usuario-expediente. | ExpedienteService.resolverPropio. |
| 16 | ¿Qué si falla catálogo? | Catálogo tiene error/reintento propio; expediente se conserva. | Expediente.jsx. |
| 17 | ¿Qué hace cascada? | Cambiar provincia limpia cantón/distrito; cantón limpia distrito. | Expediente.jsx. |
| 18 | ¿Cómo asegura WEB4 propiedad? | Identidad de sesión y query por ID+identidad. | PrematriculaService/Repository. |
| 19 | ¿Dónde valida curso/carrera? | Service/validador con datos reales del curso. | PrematriculaValidador.java. |
| 20 | ¿Evita duplicados? | No entre solicitudes distintas/concurrencia; pendiente. | PrematriculaService/Repository. |
| 21 | ¿Por qué paginación React? | Preserva contrato arreglo. | Prematricula.jsx. |
| 22 | ¿Es parametrizada? | No, fija 10 según constante. | Prematricula.jsx. |
| 23 | ¿Qué registra ADM24? | Estado anterior/actual del nombre, no secretos. | UsuarioService/Bitácora. |
| 24 | ¿Qué hace BCrypt? | Hash adaptativo, se verifica candidata contra hash. | PasswordEncoder/UsuarioService. |
| 25 | ¿Por qué 72 bytes? | BCrypt limita bytes; Unicode no equivale a caracteres. | Perfil.jsx y Usuario. |
| 26 | ¿Qué si falta parámetro? | Error claro, sin fallback. | Política y cliente Parámetro. |
| 27 | ¿Login impone política nueva? | No debe alterar hashes existentes. | Autenticación/Usuario. |
| 28 | ¿Qué son tres capas? | Controller HTTP, Service negocio, Repository datos. | Prematricula*.java. |
| 29 | ¿Cómo DI? | Constructor declara, framework resuelve. | PrematriculaService/Repository; GatewayApplication. |
| 30 | ¿Qué demuestra PASS? | Evidencia funcional de criterios, no solo UI/build. | Especificación y QA. |

## 16. Quince preguntas imprescindibles

1. Gateway valida, autoriza y enruta.
2. React no es autoridad final de permisos.
3. Sesión común: AuthContext/useAuth.
4. authorizedFetch coordina renovación.
5. Backend deriva identidad de sesión.
6. WEB2 modifica solo teléfonos/dirección autorizados.
7. Territorio se valida en UI y servidor.
8. WEB1 debe renderizar status/count.
9. WEB4 valida propiedad, curso/carrera, nivel y período.
10. WEB4 debe prevenir duplicidad entre solicitudes.
11. Paginación es local, fija 10.
12. ADM24: 8–30, mayúscula/número.
13. Bitácora excluye contraseña/token/hash.
14. Logout sincroniza pestañas, no revocación global.
15. PASS exige evidencia por criterio.

## 17. Diez preguntas difíciles

1. **¿Por qué backend valida si UI oculta?** API se invoca sin UI; servidor protege.
2. **¿Cómo evitar duplicados concurrentes?** Definir clave de negocio y garantía atómica; SELECT previo tiene carrera.
3. **¿Qué ocurre con respuesta vieja?** request IDs/guardas evitan reemplazo obsoleto.
4. **401 vs 503.** Token inválido vs dependencia no disponible.
5. **¿Por qué bytes?** Límite BCrypt se mide en bytes.
6. **¿Riesgo de email en body?** Elegir otro usuario; identidad debe derivarse de token.
7. **¿Auditoría cliente garantiza login?** No, se registra en backend.
8. **¿Qué separa error Dirección?** Consultas/estados independientes.
9. **¿Por qué no paginar servidor?** Contrato común es arreglo; cambio requiere coordinación.
10. **¿Cumplen todo SOLID?** Hay evidencia en capas/DI; no afirmar O/L/I sin sustento.

## 18. Resumen oral de arquitectura (2 minutos)

“Nuevo Avatar separa React de los servicios de negocio. React usa React Router, AuthContext para sesión y un módulo API para hablar con Gateway. El Gateway es ASP.NET Core y usa un catálogo explícito de rutas: cada descriptor indica verbo, destino y requisitos de rol/módulo. Antes de reenviar valida token con Autenticación y permisos en servidor.

Los microservicios separan transporte, negocio y persistencia mediante Controller, Service y Repository. Los repositorios Java inspeccionados usan JdbcTemplate para SQL Server con parámetros. Integraciones internas consultan otros servicios y Bitácora registra operaciones sin credenciales.

En WEB2 y WEB4, propiedad no depende de ocultar botones: backend deriva identidad de sesión y limita la operación al estudiante. React presenta formularios y confirmaciones. Reconozco pendientes: WEB1 todavía no representa resultados que sí consulta; WEB4 necesita garantía de duplicados concurrentes y paginación parametrizada; ADM1 tiene detalles responsive/navegación; ADM24 no persiste edición de correo estudiantil. Debo cerrar y verificar esos criterios antes de declarar todo completo.”

## 19. Explicación de Gateway (1 minuto)

“El Gateway es la entrada común. CatalogoRutas declara ruta pública, verbo, ruta interna, servicio y permisos. SeguridadGateway valida Bearer con Autenticación, resuelve rol/módulo. Luego Gateway transforma y reenvía con el forwarder. Si falla transporte, devuelve 502. React no llama puertos internos directamente porque perdería el camino común de autorización y ruteo.”

## 20. Archivos que conviene abrir

1. NuevoAvatar.Gateway/CatalogoRutas.cs
2. NuevoAvatar.Gateway/GatewayApplication.cs
3. NuevoAvatar.Gateway/Gateway.Seguridad/SeguridadGateway.cs
4. NuevoAvatar.Estudiante.React/src/context/AuthContext.jsx
5. NuevoAvatar.Estudiante.React/src/services/api.js
6. NuevoAvatar.Estudiante.React/src/routes/AppRoutes.jsx
7. NuevoAvatar.Estudiante.React/src/layouts/MainLayout.jsx
8. NuevoAvatar.Estudiante.React/src/components/Sidebar/Sidebar.jsx
9. NuevoAvatar.Estudiante.React/src/pages/Estudiante/InicioEstudiante.jsx
10. NuevoAvatar.Estudiante.React/src/pages/Estudiante/Expediente.jsx
11. NuevoAvatar.Expediente/src/main/java/.../ExpedienteController.java
12. NuevoAvatar.Expediente/src/main/java/.../ExpedienteService.java
13. NuevoAvatar.Expediente/src/main/java/.../ExpedienteRepository.java
14. NuevoAvatar.Estudiante.React/src/pages/Estudiante/Prematricula.jsx
15. NuevoAvatar.Prematricula/src/main/java/.../PrematriculaController.java
16. NuevoAvatar.Prematricula/src/main/java/.../PrematriculaService.java
17. NuevoAvatar.Prematricula/src/main/java/.../PrematriculaRepository.java
18. NuevoAvatar.Prematricula/src/main/java/.../PrematriculaValidador.java
19. NuevoAvatar.Estudiante.React/src/pages/Estudiante/Perfil.jsx
20. NuevoAvatar.Usuario/src/main/java/.../UsuarioService.java
21. docs/segundo_avance/requerimientos/web-estudiantes.md
22. docs/segundo_avance/requerimientos/politica-contrasena-adm24.md

Sustituye ... por el paquete real; no son directorios literales.

## 21. Pendientes finales

- WEB1: representar status/count/error en JSX y luego hacer recorrido real.
- WEB4: prevenir duplicados/concurrencia con decisión backend/BD; usar TAMPAG si contrato aprobado lo requiere.
- ADM1: corregir estado activo, visibilidad móvil y footer; validar visualmente.
- ADM24: no afirmar cambio de correo; confirmar parámetros en ambiente; logout local no revoca globalmente.
- WEB2: cuenta QA con vínculo inequívoco y persistencia comprobada.
- QA: esta guía no ejecutó pruebas/builds. Auditoría 6 y pruebas reportadas son evidencia histórica atribuida, no ejecución de esta revisión.

### Referencias

- docs/segundo_avance/planificacion/backlog.md
- docs/segundo_avance/requerimientos/web-estudiantes.md
- docs/segundo_avance/requerimientos/politica-contrasena-adm24.md
- docs/segundo_avance/auditoria/auditoria_avance6.md
- docs/segundo_avance/auditoria/pendientes_auditoria6.md

**Regla de defensa:** presenta una petición y explica quién autentica, autoriza, valida propiedad, aplica reglas y persiste. Si un criterio sigue pendiente, dilo y señala el cambio que falta.
