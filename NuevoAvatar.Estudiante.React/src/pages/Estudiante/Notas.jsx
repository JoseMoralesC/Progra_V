import { useCallback, useEffect, useState } from 'react'
import { useAuth } from '../../context/AuthContext'
import { useNotifications } from '../../context/NotificationContext'
import { obtenerMatriculasPropias, obtenerNotasPropias } from '../../services/api'

export default function NotasEstudiante() {
    const { authorizedFetch } = useAuth(); const { notify } = useNotifications()
    const [cursos, setCursos] = useState([]); const [notas, setNotas] = useState({}); const [error, setError] = useState(''); const [cargando, setCargando] = useState(true)
    const cargar = useCallback(async () => { setCargando(true); setError(''); try {
        const matriculas = await authorizedFetch(token => obtenerMatriculasPropias(token)); setCursos(matriculas || [])
        const entradas = await Promise.all((matriculas || []).map(async item => [item.id, await authorizedFetch(token => obtenerNotasPropias(item.cursoId, item.grupoId, token))]))
        setNotas(Object.fromEntries(entradas))
    } catch (e) { const mensaje = e.message || 'No fue posible cargar tus notas.'; setError(mensaje); notify(mensaje, 'error') } finally { setCargando(false) } }, [authorizedFetch, notify])
    useEffect(() => { cargar() }, [cargar])
    return <section className="portal-page" aria-labelledby="mis-notas-title"><div className="page-heading"><p className="eyebrow">Portal estudiantil</p><h1 id="mis-notas-title">Mis notas</h1><p>Consulta tus rubros, notas y acumulado. Esta vista no permite editar calificaciones.</p></div>{error && <p className="status status-danger" role="alert">{error}</p>}{cargando ? <p role="status">Cargando tus notas…</p> : !cursos.length ? <p className="status" role="status">No tienes cursos matriculados.</p> : <div className="card-grid">{cursos.map(item => { const lista = notas[item.id] || []; const acumulado = lista.reduce((total, nota) => total + Number(nota.nota || 0) * Number(nota.porcentaje || 0) / 100, 0); return <article className="card" key={item.id}><h2>{item.cursoNombre || `Curso ${item.cursoId}`}</h2><p><strong>Acumulado:</strong> {acumulado.toFixed(2)}</p>{lista.length ? <ul>{lista.map(nota => <li key={nota.id}>{nota.rubro}: {nota.nota} ({nota.porcentaje}%)</li>)}</ul> : <p>No hay notas registradas.</p>}</article> })}</div>}</section>
}
