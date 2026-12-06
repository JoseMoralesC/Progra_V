import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { Navigate, Outlet, Route, Routes, useLocation, useNavigate } from 'react-router-dom'
import MainLayout from '../layouts/MainLayout'
import StudentLayout from '../layouts/StudentLayout'
import Login from '../pages/Login/Login'
import ProtectedRoute from '../components/ProtectedRoute'
import { Dashboard } from '../pages/Dashboard/Dashboard.jsx'
import { Instituciones } from '../pages/Instituciones/Instituciones.jsx'
import { Parametros } from '../pages/Parametros/Parametros.jsx'
import { Roles } from '../pages/Roles/Roles.jsx'
import { Usuarios } from '../pages/Usuarios/Usuarios.jsx'
import { Expedientes } from '../pages/Expedientes/Expedientes.jsx'
import { Matriculas } from '../pages/Matriculas/Matriculas.jsx'
import { Prematriculas } from '../pages/Prematriculas/Prematriculas.jsx'
import { Facturas } from '../pages/Facturas/Facturas.jsx'
import { Pagos } from '../pages/Pagos/Pagos.jsx'
import { BackToHomeButton } from '../components/BackToHomeButton'
import InicioEstudiante from '../pages/Estudiante/InicioEstudiante'
import Expediente from '../pages/Estudiante/Expediente'
import Prematricula from '../pages/Estudiante/Prematricula'
import CursosEstudiante from '../pages/Estudiante/Cursos'
import NotasEstudiante from '../pages/Estudiante/Notas'
import Historial from '../pages/Estudiante/Historial'
import { ListadoEstudiantes } from '../pages/Reportes/ListadoEstudiantes.jsx'
import { HistorialAdministrativo } from '../pages/Reportes/HistorialAdministrativo.jsx'
import MiMatricula from '../pages/Estudiante/MiMatricula'
import Finanzas from '../pages/Estudiante/Finanzas'
import Perfil from '../pages/Perfil/Perfil'
import { useAuth } from '../context/AuthContext'
import { useNotifications } from '../context/NotificationContext'
import { crearClienteAutenticado, obtenerMenu, registrarEventoInterfaz } from '../services/api'
import { esEstudiante } from '../navigation/studentNavigation'
import { Notas } from '../../../web/jose/src/Notas.jsx'
import { Grupos } from '../../../web/jose/src/Grupos.jsx'
import { Bitacoras } from '../../../web/jose/src/Bitacoras.jsx'
import { Modulos } from '../../../web/ramses/src/Modulos.jsx'
import { Carreras } from '../../../web/ramses/src/Carreras.jsx'
import { Cursos } from '../../../web/ramses/src/Cursos.jsx'
import { Profesores } from '../../../web/ramses/src/Profesores.jsx'
import { Periodos } from '../../../web/ramses/src/Periodos.jsx'
import { Notificaciones } from '../../../web/ramses/src/Notificaciones.jsx'
import { WelcomeModal } from '../components/WelcomeModal'
import '../styles/mantenimientos.css'

const adminMenu = [
    { idModulo: 'ADM8', label: 'Instituciones', path: '/instituciones', icon: '▦' },
    { idModulo: 'ADM6', label: 'Parámetros', path: '/parametros', icon: '▤' },
    { idModulo: 'ADM5', label: 'Roles', path: '/roles', icon: '▧' },
    { idModulo: 'ADM4', label: 'Usuarios', path: '/usuarios', icon: '♙' },
    { idModulo: 'ADM16', label: 'Expedientes', path: '/expedientes', icon: '▤' },
    { idModulo: 'ADM15', label: 'Matrículas', path: '/matriculas', icon: '▤' },
    { idModulo: 'ADM14', label: 'Prematrículas', path: '/prematriculas', icon: '▤' },
    { idModulo: 'ADM20', label: 'Facturas', path: '/facturas', icon: '▤' },
    { idModulo: 'ADM21', label: 'Pagos', path: '/pagos', icon: '▤' },
    { idModulo: 'ADM7', label: 'Módulos', path: '/modulos', icon: '▦' },
    { idModulo: 'ADM9', label: 'Carreras', path: '/carreras', icon: '▤' },
    { idModulo: 'ADM10', label: 'Cursos', path: '/cursos', icon: '▤' },
    { idModulo: 'ADM11', label: 'Profesores', path: '/profesores', icon: '♙' },
    { idModulo: 'ADM12', label: 'Periodos', path: '/periodos', icon: '▤' },
    { idModulo: 'ADM13', label: 'Grupos', path: '/grupos', icon: '\u25a4' },
    { idModulo: 'ADM23', label: 'Bitacoras', path: '/bitacoras', icon: '\u25a4' },
    { idModulo: 'ADM22', label: 'Notificaciones', path: '/notificaciones', icon: '▤' },
    { idModulo: 'ADM19', label: 'Listados de estudiantes', path: '/listados-estudiantes', icon: '▤' },
    { idModulo: 'ADM18', label: 'Historial académico', path: '/historial-academico', icon: '▤' },
    { idModulo: 'ADM17', label: 'Notas', path: '/notas', icon: '▤' }
]

const rutasCriticas = new Set([
    '/inicio', '/instituciones', '/parametros', '/roles', '/usuarios', '/expedientes', '/matriculas', '/prematriculas', '/facturas', '/pagos', '/modulos',
    '/carreras', '/cursos', '/profesores', '/periodos', '/grupos', '/bitacoras', '/notificaciones', '/notas',
    '/estudiante', '/estudiante/expediente', '/estudiante/prematricula', '/estudiante/cursos',
    '/estudiante/notas', '/estudiante/historial', '/estudiante/finanzas', '/estudiante/perfil', '/estudiante/matricula', '/perfil'
])

function AuditoriaInterfaz() {
    const { session, authorizedFetch } = useAuth()
    const { notifications } = useNotifications()
    const location = useLocation()
    const ultimaRuta = useRef('')
    const erroresRegistrados = useRef(new Set())
    const alertasRegistradas = useRef(new WeakSet())
    const ultimoErrorUi = useRef({ ruta: '', momento: 0 })

    const registrarErrorUi = useCallback(ruta => {
        const momento = Date.now()
        if (ultimoErrorUi.current.ruta === ruta && momento - ultimoErrorUi.current.momento < 1200) return
        ultimoErrorUi.current = { ruta, momento }
        authorizedFetch(token => registrarEventoInterfaz('error-ui', ruta, token)).catch(() => {
            // El texto del error no se envía ni se crea un aviso recursivo por fallar Bitácora.
        })
    }, [authorizedFetch])

    useEffect(() => {
        if (session?.user) return
        ultimaRuta.current = ''
        erroresRegistrados.current.clear()
        alertasRegistradas.current = new WeakSet()
        ultimoErrorUi.current = { ruta: '', momento: 0 }
    }, [session?.user])

    useEffect(() => {
        const ruta = location.pathname
        if (!session?.user || !rutasCriticas.has(ruta) || ultimaRuta.current === ruta) return
        ultimaRuta.current = ruta
        if (ruta === '/inicio') return
        authorizedFetch(token => registrarEventoInterfaz('navegacion', ruta, token)).catch(() => {
            // La falta de Bitácora no debe generar bucles ni alterar la navegación original.
        })
    }, [authorizedFetch, location.pathname, session?.user])

    useEffect(() => {
        if (!session?.user || !rutasCriticas.has(location.pathname)) return
        for (const notification of notifications) {
            if (notification.type !== 'error' || erroresRegistrados.current.has(notification.id)) continue
            erroresRegistrados.current.add(notification.id)
            if (erroresRegistrados.current.size > 200) {
                const masAntiguo = erroresRegistrados.current.values().next().value
                erroresRegistrados.current.delete(masAntiguo)
            }
            registrarErrorUi(location.pathname)
        }
    }, [location.pathname, notifications, registrarErrorUi, session?.user])

    useEffect(() => {
        if (!session?.user || !rutasCriticas.has(location.pathname)) return undefined
        const registrarAlerta = elemento => {
            if (!(elemento instanceof HTMLElement) || elemento.getAttribute('role') !== 'alert' ||
                !elemento.textContent?.trim() || alertasRegistradas.current.has(elemento)) return
            alertasRegistradas.current.add(elemento)
            registrarErrorUi(location.pathname)
        }
        const revisarNodo = nodo => {
            if (!(nodo instanceof HTMLElement)) return
            registrarAlerta(nodo)
            nodo.querySelectorAll('[role="alert"]').forEach(registrarAlerta)
        }
        const observer = new MutationObserver(registros => {
            for (const registro of registros) {
                if (registro.type === 'characterData') {
                    revisarNodo(registro.target.parentElement)
                    continue
                }
                registro.addedNodes.forEach(revisarNodo)
            }
        })
        observer.observe(document.body, { childList: true, characterData: true, subtree: true })
        revisarNodo(document.body)
        return () => observer.disconnect()
    }, [location.pathname, registrarErrorUi, session?.user])
    useEffect(() => {
        const ruta = location.pathname
        if (!session?.user || !rutasCriticas.has(ruta)) return undefined

        const registrarExcepcionGlobal = () => registrarErrorUi(ruta)
        const registrarPromesaNoControlada = () => registrarErrorUi(ruta)

        window.addEventListener('error', registrarExcepcionGlobal)
        window.addEventListener('unhandledrejection', registrarPromesaNoControlada)

        return () => {
            window.removeEventListener('error', registrarExcepcionGlobal)
            window.removeEventListener('unhandledrejection', registrarPromesaNoControlada)
        }
    }, [location.pathname, registrarErrorUi, session?.user])

    return null
}

function roleOf(user) {
    return String(user?.nombreRol || user?.idRol || '').trim().toLocaleUpperCase('es')
}

function permitePerfil(modulo, rol, perfil = 'ADMINISTRADOR') {
    if (modulo === 'ADM18') return rol === 'ADMINISTRADOR' || rol === 'PROFESOR'
    return Array.isArray(perfil) ? perfil.includes(rol) : rol === perfil
}

function AdminPage({ title, children, modulo, perfil }) {
    const { session, logout, authorizedFetch } = useAuth()
    const navigate = useNavigate()
    const [modulos, setModulos] = useState([])
    const [errorMenu, setErrorMenu] = useState('')
    const [permisosCargados, setPermisosCargados] = useState(false)
    const cliente = useMemo(() => crearClienteAutenticado(authorizedFetch), [authorizedFetch])
    const user = useMemo(() => session?.user || {}, [session?.user])
    const role = roleOf(user)
    const actualizarMenu = useCallback(async () => {
        const menu = await authorizedFetch(token => obtenerMenu(token))
        if (!Array.isArray(menu)) throw new Error('No se pudieron comprobar los permisos.')
        const activos = menu.filter(item => item?.activo !== false)
        setModulos(activos)
        setErrorMenu('')
        setPermisosCargados(true)
        return activos
    }, [authorizedFetch])
    useEffect(() => {
        let vigente = true
        actualizarMenu()
            .then(menu => { if (vigente && Array.isArray(menu)) {
                setModulos(actuales => JSON.stringify(actuales) === JSON.stringify(menu) ? actuales : menu)
            } })
            .catch(error => { if (vigente) { setModulos([]); setErrorMenu(error.message); setPermisosCargados(true) } })
        return () => { vigente = false }
    }, [actualizarMenu])
    const dashboardUser = useMemo(() => ({
        ...user,
        usuarioID: user.usuarioID || user.email || session?.email || '',
        rol: role,
        modulos
    }), [user, session?.email, role, modulos])

    function handleLogout() {
        logout()
        navigate('/login', { replace: true })
    }

    return (
        <MainLayout
            pageTitle={title}
            breadcrumbItems={[{ label: 'Inicio', path: '/inicio' }, { label: title }]}
            user={{ ...user, rol: user.nombreRol || user.idRol }}
            menuItems={[{ label: 'Inicio', path: '/inicio', icon: '⌂' },
                ...adminMenu.filter(item => permitePerfil(item.idModulo, role, item.idModulo === 'ADM17' ? 'PROFESOR' : item.idModulo === 'ADM13' ? ['ADMINISTRADOR', 'PROFESOR'] : 'ADMINISTRADOR') &&
                    modulos.some(modulo => modulo.idModulo === item.idModulo))
                    .map(item => ({ ...item, label: modulos.find(m => m.idModulo === item.idModulo)?.nombreModulo || item.label }))
                    .sort((a, b) => (modulos.find(m => m.idModulo === a.idModulo)?.orden ?? 0) - (modulos.find(m => m.idModulo === b.idModulo)?.orden ?? 0))]}
            systemName="Nuevo Avatar"
            sectionTitle="ADMINISTRACIÓN"
            footerText="Sistema administrativo"
            onLogout={handleLogout}
        >
            {errorMenu ? <section className="panel" role="alert"><h2>No se pudieron comprobar los permisos</h2><p>{errorMenu}</p>
                <button type="button" className="btn btn-soft" onClick={() => actualizarMenu().catch(() => {})}>Reintentar</button> <BackToHomeButton /></section>
                : !permisosCargados ? <section className="panel" role="status">Comprobando permisos…</section>
                : modulo && (!permitePerfil(modulo, role, perfil) || !modulos.some(m => m.idModulo === modulo))
                    ? <section className="panel" role="alert"><h2>Acceso restringido</h2><p>No tienes permiso para esta pantalla.</p><BackToHomeButton /></section>
                    : <>{modulo && <BackToHomeButton />}
                        <div className={modulo === 'ADM17' ? 'notas-integradas' : modulo ? 'ramses-integradas' : undefined}>
                            {children({ cliente, usuario: dashboardUser, actualizarMenu })}
                        </div></>}
        </MainLayout>
    )
}

function AdminRoleGate() {
    const { session } = useAuth()
    if (esEstudiante(session?.user)) return <Navigate to="/estudiante" replace />
    const role = roleOf(session?.user)
    if (!['ADMINISTRADOR', 'PROFESOR'].includes(role)) return <Navigate to="/login" replace />
    return <Outlet />
}

function DashboardRoute() {
    const { session } = useAuth()
    if (esEstudiante(session?.user)) return <Navigate to="/estudiante" replace />
    return <AdminPage title="Inicio">{({ cliente, usuario }) => <Dashboard cliente={cliente} usuario={usuario} />}</AdminPage>
}

async function huellaUsuarioBienvenida(usuario) {
    const identidad = String(usuario?.usuarioID || usuario?.email || '').trim().toLocaleLowerCase('es')
    try {
        const digest = await window.crypto.subtle.digest('SHA-256', new TextEncoder().encode(identidad))
        return Array.from(new Uint8Array(digest), byte => byte.toString(16).padStart(2, '0')).join('')
    } catch {
        let hash = 2166136261
        for (const caracter of identidad) hash = Math.imul(hash ^ caracter.charCodeAt(0), 16777619)
        return (hash >>> 0).toString(16)
    }
}

function WelcomeCoordinator() {
    const { session } = useAuth()
    const location = useLocation()
    const navigate = useNavigate()
    const [bienvenida, setBienvenida] = useState(null)
    const procesada = useRef('')
    const usuario = session?.user
    const rol = roleOf(usuario)

    useEffect(() => {
        if (!usuario || location.pathname === '/login' || !['ADMINISTRADOR', 'ESTUDIANTE'].includes(rol)) return undefined
        const control = new AbortController()

        huellaUsuarioBienvenida(usuario).then(huella => {
            if (control.signal.aborted) return
            const sessionId = session?.welcomeSessionId || 'inicio'
            const clave = `nuevo-avatar.welcome.v1:${sessionId}:${huella}`
            if (procesada.current === clave) return
            procesada.current = clave
            try {
                if (sessionStorage.getItem(clave)) return
                sessionStorage.setItem(clave, 'mostrada')
            } catch {
                // La referencia en memoria evita reaperturas por render mientras la app siga montada.
            }
            setBienvenida({ clave, sessionId, identidad: String(usuario.usuarioID || usuario.email || '').trim().toLocaleLowerCase('es'),
                nombre: String(usuario.nombre || '').trim(), esEstudiante: rol === 'ESTUDIANTE' })
        })
        return () => control.abort()
    }, [location.pathname, rol, session?.welcomeSessionId, usuario])

    const identidadActual = String(usuario?.usuarioID || usuario?.email || '').trim().toLocaleLowerCase('es')
    if (location.pathname === '/login' || !['ADMINISTRADOR', 'ESTUDIANTE'].includes(rol) || !bienvenida ||
        bienvenida.sessionId !== (session?.welcomeSessionId || 'inicio') || bienvenida.identidad !== identidadActual) return null

    function continuar() {
        const rutaActualEsDelPortal = bienvenida.esEstudiante
            ? location.pathname === '/estudiante' || location.pathname.startsWith('/estudiante/')
            : location.pathname !== '/login' && !location.pathname.startsWith('/estudiante/')
        if (!rutaActualEsDelPortal) navigate(bienvenida.esEstudiante ? '/estudiante' : '/inicio')
        setBienvenida(null)
    }

    return <WelcomeModal nombre={bienvenida.nombre} esEstudiante={bienvenida.esEstudiante}
        onCerrar={() => setBienvenida(null)} onContinuar={continuar} />
}

export default function AppRoutes() {
    const { session } = useAuth()
    const home = esEstudiante(session?.user) ? '/estudiante' : '/inicio'

    return (
        <>
        <AuditoriaInterfaz />
        <WelcomeCoordinator />
        <Routes>
            <Route path="/" element={<Navigate to={home} replace />} />
            <Route path="/login" element={<Login />} />

            <Route element={<ProtectedRoute />}>
                <Route path="/estudiante" element={<StudentLayout />}>
                    <Route index element={<InicioEstudiante />} />
                    <Route path="expediente" element={<Expediente />} />
                    <Route path="prematricula" element={<Prematricula />} />
                    <Route path="cursos" element={<CursosEstudiante />} />
                    <Route path="notas" element={<NotasEstudiante />} />
                    <Route path="historial" element={<Historial />} />
                    <Route path="matricula" element={<MiMatricula />} />
                    <Route path="finanzas" element={<Finanzas />} />
                    <Route path="perfil" element={<Perfil />} />
                </Route>

                <Route element={<AdminRoleGate />}>
                    <Route path="/inicio" element={<DashboardRoute />} />
                    <Route path="/instituciones" element={<AdminPage title="Instituciones" modulo="ADM8" perfil="ADMINISTRADOR">{({ cliente }) => <Instituciones cliente={cliente} />}</AdminPage>} />
                    <Route path="/parametros" element={<AdminPage title="Parámetros" modulo="ADM6" perfil="ADMINISTRADOR">{({ cliente }) => <Parametros cliente={cliente} />}</AdminPage>} />
                    <Route path="/roles" element={<AdminPage title="Roles y permisos" modulo="ADM5" perfil="ADMINISTRADOR">{({ cliente, actualizarMenu }) => <Roles cliente={cliente} onPermisosActualizados={actualizarMenu} />}</AdminPage>} />
                    <Route path="/usuarios" element={<AdminPage title="Usuarios" modulo="ADM4" perfil="ADMINISTRADOR">{({ cliente }) => <Usuarios cliente={cliente} />}</AdminPage>} />
                    <Route path="/expedientes" element={<AdminPage title="Expedientes" modulo="ADM16" perfil="ADMINISTRADOR">{({ cliente }) => <Expedientes cliente={cliente} />}</AdminPage>} />
                    <Route path="/listados-estudiantes" element={<AdminPage title="Listados de estudiantes" modulo="ADM19">
                        {({ cliente }) => <ListadoEstudiantes cliente={cliente} auditarExportacion={formato =>
                            cliente.request('/gateway/auditoria/reportes/listado/' + formato, { method: 'POST' })} />}
                    </AdminPage>} />
                    <Route path="/historial-academico" element={<AdminPage title="Historial académico" modulo="ADM18">
                        {({ cliente, usuario }) => <HistorialAdministrativo cliente={cliente}
                            esProfesor={roleOf(usuario) === 'PROFESOR'} auditarExportacion={formato =>
                            cliente.request('/gateway/auditoria/reportes/historial/' + formato, { method: 'POST' })} />}
                    </AdminPage>} />
                    <Route path="/matriculas" element={<AdminPage title="Matrículas" modulo="ADM15" perfil="ADMINISTRADOR">{({ cliente }) => <Matriculas cliente={cliente} />}</AdminPage>} />
                    <Route path="/prematriculas" element={<AdminPage title="Prematrículas" modulo="ADM14" perfil="ADMINISTRADOR">{({ cliente }) => <Prematriculas cliente={cliente} />}</AdminPage>} />
                    <Route path="/facturas" element={<AdminPage title="Facturas" modulo="ADM20" perfil="ADMINISTRADOR">{({ cliente }) => <Facturas cliente={cliente} />}</AdminPage>} />
                    <Route path="/pagos" element={<AdminPage title="Pagos" modulo="ADM21" perfil="ADMINISTRADOR">{({ cliente }) => <Pagos cliente={cliente} />}</AdminPage>} />
                    <Route path="/notas" element={<AdminPage title="Notas" modulo="ADM17" perfil="PROFESOR">{({ cliente }) => <Notas cliente={cliente} />}</AdminPage>} />
                    <Route path="/perfil" element={<AdminPage title="Perfil">{() => <Perfil />}</AdminPage>} />
                    <Route path="/modulos" element={<AdminPage title="Módulos" modulo="ADM7" perfil="ADMINISTRADOR">{({ cliente }) => <Modulos cliente={cliente} />}</AdminPage>} />
                    <Route path="/carreras" element={<AdminPage title="Carreras" modulo="ADM9" perfil="ADMINISTRADOR">{({ cliente }) => <Carreras cliente={cliente} />}</AdminPage>} />
                    <Route path="/cursos" element={<AdminPage title="Cursos" modulo="ADM10" perfil="ADMINISTRADOR">{({ cliente }) => <Cursos cliente={cliente} />}</AdminPage>} />
                    <Route path="/profesores" element={<AdminPage title="Profesores" modulo="ADM11" perfil="ADMINISTRADOR">{({ cliente }) => <Profesores cliente={cliente} />}</AdminPage>} />
                    <Route path="/bitacoras" element={<AdminPage title="Bitacoras" modulo="ADM23" perfil="ADMINISTRADOR">{({ cliente }) => <Bitacoras cliente={cliente} />}</AdminPage>} />
                    <Route path="/grupos" element={<AdminPage title="Grupos" modulo="ADM13" perfil={["ADMINISTRADOR", "PROFESOR"]}>{({ cliente, usuario }) => <Grupos cliente={cliente} usuario={usuario} />}</AdminPage>} />
                    <Route path="/periodos" element={<AdminPage title="Periodos" modulo="ADM12" perfil="ADMINISTRADOR">{({ cliente }) => <Periodos cliente={cliente} />}</AdminPage>} />
                    <Route path="/notificaciones" element={<AdminPage title="Notificaciones" modulo="ADM22" perfil="ADMINISTRADOR">{({ cliente }) => <Notificaciones cliente={cliente} />}</AdminPage>} />
                </Route>
            </Route>

            <Route path="*" element={<Navigate to={home} replace />} />
        </Routes>
        </>
    )
}
