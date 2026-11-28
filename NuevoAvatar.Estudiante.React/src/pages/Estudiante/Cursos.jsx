import { useCallback, useEffect, useState } from 'react'
import { useAuth } from '../../context/AuthContext'
import { useNotifications } from '../../context/NotificationContext'
import { obtenerMatriculasPropias } from '../../services/api'

export default function Cursos() {
    const { authorizedFetch } = useAuth()
    const { notify } = useNotifications()
    const [matriculas, setMatriculas] = useState([])
    const [cargando, setCargando] = useState(true)
    const [error, setError] = useState('')
    const cargar = useCallback(async () => {
        setCargando(true); setError('')
        try { const datos = await authorizedFetch(token => obtenerMatriculasPropias(token)); setMatriculas(Array.isArray(datos) ? datos : []) }
        catch (e) { const mensaje = e.message || 'No fue posible cargar tus cursos.'; setError(mensaje); notify(mensaje, 'error') }
        finally { setCargando(false) }
    }, [authorizedFetch, notify])
    useEffect(() => { cargar() }, [cargar])
    return <section className="portal-page" aria-labelledby="mis-cursos-title">
        <div className="page-heading"><p className="eyebrow">Portal estudiantil</p><h1 id="mis-cursos-title">Mis cursos</h1><p>Consulta tus matrículas activas y el grupo asignado.</p></div>
        {error && <p className="status status-danger" role="alert">{error}</p>}
        {cargando ? <p role="status">Cargando tus cursos…</p> : !matriculas.length ? <p className="status" role="status">No tienes matrículas activas para mostrar.</p> : <div className="card-grid" aria-label="Cursos matriculados">{matriculas.map(item => <article className="card" key={item.id}><h2>{item.cursoNombre || `Curso ${item.cursoId}`}</h2><p><strong>Grupo:</strong> {item.numeroGrupo ? `Grupo ${item.numeroGrupo}` : item.grupoId}</p>{item.horario && <p><strong>Horario:</strong> {item.horario}</p>}<p><strong>Período:</strong> {item.periodoId}</p><p><strong>Estado:</strong> {item.estado}</p><p className="muted">Las opciones de notas e historial se habilitarán en sus historias correspondientes.</p></article>)}</div>}
    </section>
}
