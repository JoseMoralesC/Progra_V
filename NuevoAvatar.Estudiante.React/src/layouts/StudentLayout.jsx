import { Navigate, Outlet, useLocation, useNavigate } from 'react-router-dom'
import MainLayout from './MainLayout'
import { useAuth } from '../context/AuthContext'
import { useNotifications } from '../context/NotificationContext'
import { esEstudiante } from '../navigation/studentNavigation'

export default function StudentLayout() {
    const { session, logout } = useAuth()
    const { notify } = useNotifications()
    const location = useLocation()
    const navigate = useNavigate()

    if (!esEstudiante(session?.user)) return <Navigate to="/inicio" replace />

    function handleLogout() {
        logout()
        notify('Sesión cerrada en este navegador.', 'info')
        navigate('/login', { replace: true })
    }

    const pageTitle = location.pathname === '/estudiante/historial' ? 'Mi historial académico'
        : location.pathname === '/estudiante/notas' ? 'Mis notas'
        : location.pathname === '/estudiante/cursos' ? 'Mis cursos'
        : location.pathname === '/estudiante/expediente' ? 'Mi expediente'
        : location.pathname === '/estudiante/perfil' ? 'Mi perfil'
            : location.pathname === '/estudiante/matricula' ? 'Mi matrícula'
            : location.pathname === '/estudiante/prematricula' ? 'Mis prematrículas'
                : location.pathname === '/estudiante/finanzas' ? 'Mis facturas y pagos' : 'Inicio del estudiante'
    const breadcrumbItems = pageTitle === 'Inicio del estudiante'
        ? [{ label: 'Inicio' }]
        : [{ label: 'Inicio', path: '/estudiante' }, { label: pageTitle }]

    return (
        <MainLayout
            pageTitle={pageTitle}
            breadcrumbItems={breadcrumbItems}
            user={{ ...session.user, rol: session.user.nombreRol || session.user.idRol }}
            menuItems={[
                { id: 'portal-inicio', label: 'Inicio', path: '/estudiante', icon: '⌂' },
                { id: 'portal-expediente', label: 'Mi expediente', path: '/estudiante/expediente', icon: '▤' },
                { id: 'portal-prematricula', label: 'Mis prematrículas', path: '/estudiante/prematricula', icon: '▧' },
                { id: 'portal-cursos', label: 'Mis cursos', path: '/estudiante/cursos', icon: '▦' },
                { id: 'portal-notas', label: 'Mis notas', path: '/estudiante/notas', icon: '▤' },
                { id: 'portal-historial', label: 'Mi historial', path: '/estudiante/historial', icon: '▥' },
                { id: 'portal-matricula', label: 'Mi matrícula', path: '/estudiante/matricula', icon: '▤' },
                { id: 'portal-finanzas', label: 'Mis facturas y pagos', path: '/estudiante/finanzas', icon: '▤' },
                { id: 'portal-perfil', label: 'Mi perfil', path: '/estudiante/perfil', icon: '◉' }
            ]}
            menuStatus="ready"
            systemName="Nuevo Avatar"
            sectionTitle="PORTAL ESTUDIANTIL"
            footerText="Portal estudiantil"
            mostrarFooter={!['/estudiante/perfil', '/estudiante/expediente'].includes(location.pathname)}
            onLogout={handleLogout}
        >
            <Outlet />
        </MainLayout>
    )
}
