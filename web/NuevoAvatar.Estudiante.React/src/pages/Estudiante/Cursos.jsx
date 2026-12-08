import { useCallback, useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { useAuth } from '../../context/AuthContext'
import { useNotifications } from '../../context/NotificationContext'
import { obtenerMatriculasPropias } from '../../services/api'

export default function Cursos() {
    const { authorizedFetch } = useAuth()
    const { notify } = useNotifications()
    const [matriculas, setMatriculas] = useState([])
    const [cargando, setCargando] = useState(true)
    const [error, setError] = useState('')
    const [periodo, setPeriodo] = useState('')
    const [cursoGrupo, setCursoGrupo] = useState('')
    const periodos = [...new Set(matriculas.map(item => item.periodoId))].sort((a, b) => b - a)
    const porPeriodo = matriculas.filter(item => !periodo || String(item.periodoId) === periodo)
    const clave = item => `${item.cursoId}/${item.grupoId}`
    const opciones = [...new Map(porPeriodo.map(item => [clave(item), item])).values()]
    const visibles = porPeriodo.filter(item => !cursoGrupo || clave(item) === cursoGrupo)
    const cargar = useCallback(async () => {
        setCargando(true); setError('')
        try { const datos = await authorizedFetch(token => obtenerMatriculasPropias(token)); setMatriculas(Array.isArray(datos) ? datos : []) }
        catch (e) { const mensaje = e.message || 'No fue posible cargar tus cursos.'; setError(mensaje); notify(mensaje, 'error') }
        finally { setCargando(false) }
    }, [authorizedFetch, notify])
    useEffect(() => { cargar() }, [cargar])
    return <section className="portal-page" aria-labelledby="mis-cursos-title">
        <div className="page-heading"><p className="eyebrow">Portal estudiantil</p><h1 id="mis-cursos-title">Mis cursos</h1><p>Consulta tus matrículas y el grupo asignado.</p></div>
        {error && <p className="status status-danger" role="alert">{error}</p>}
        {!cargando && !error && matriculas.length > 0 && <div className="card-grid">
            <label className="field">Período
                <select value={periodo} onChange={event => { setPeriodo(event.target.value); setCursoGrupo('') }}>
                    <option value="">Todos los períodos</option>
                    {periodos.map(id => <option key={id} value={id}>{id}</option>)}
                </select>
            </label>
            <label className="field">Buscar por curso o grupo
                <select value={cursoGrupo} onChange={event => setCursoGrupo(event.target.value)}>
                    <option value="">Todos los cursos y grupos</option>
                    {opciones.map(item => <option key={clave(item)} value={clave(item)}>
                        {item.cursoNombre || `Curso ${item.cursoId}`} · Grupo {item.numeroGrupo ?? item.grupoId}
                    </option>)}
                </select>
            </label>
        </div>}
        {cargando ? <p role="status">Cargando tus cursos…</p> : !error && (!matriculas.length ? <p className="status" role="status">No tienes matrículas para mostrar.</p> : !visibles.length ? <p role="status">No hay cursos que coincidan con los filtros.</p> : <div className="card-grid" aria-label="Cursos matriculados">{visibles.map(item => <article className="card" key={item.id}><h2>{item.cursoNombre || `Curso ${item.cursoId}`}</h2><p><strong>Grupo:</strong> {item.numeroGrupo ? `Grupo ${item.numeroGrupo}` : item.grupoId}</p><p><strong>Profesor:</strong> {item.profesorNombre || "No disponible"}</p>{item.horario && <p><strong>Horario:</strong> {item.horario}</p>}<p><strong>Período:</strong> {item.periodoId}</p><p><strong>Estado:</strong> {item.estado === 'ACTIVA' ? (item.periodoFinalizado ? 'Inactivo' : 'Activo') : item.estado}</p><div className="profile-actions">
            <Link className="btn btn-soft" to={`/estudiante/notas?matricula=${item.id}`}>Ver notas</Link>
            <Link className="btn btn-soft" to={`/estudiante/historial?matricula=${item.id}`}>Ver historial</Link>
        </div></article>)}</div>)}
    </section>
}
