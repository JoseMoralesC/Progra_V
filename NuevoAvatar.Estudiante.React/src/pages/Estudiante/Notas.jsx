import { useCallback, useEffect, useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { useAuth } from '../../context/AuthContext'
import { useNotifications } from '../../context/NotificationContext'
import { obtenerMatriculasPropias, obtenerNotasPropias } from '../../services/api'

export default function NotasEstudiante() {
    const { authorizedFetch } = useAuth(); const { notify } = useNotifications()
    const [cursos, setCursos] = useState([]); const [notas, setNotas] = useState({}); const [error, setError] = useState(''); const [cargando, setCargando] = useState(true)
    const [parametros] = useSearchParams()
    const matricula = parametros.get('matricula')
    const [anio, setAnio] = useState('')
    const [periodo, setPeriodo] = useState('')
    const anios = [...new Set(cursos.map(item => item.anio).filter(valor => valor != null))].sort((a, b) => b - a)
    const cursosDelAnio = cursos.filter(item => !anio || String(item.anio) === anio)
    const periodos = [...new Map(cursosDelAnio.map(item => [item.periodoId, item])).values()]
    const visibles = cursosDelAnio.filter(item => !periodo || String(item.periodoId) === periodo)
    const etiquetaPeriodo = item => item.anio != null && item.numeroPeriodo != null
        ? `${item.anio} · Período ${item.numeroPeriodo}` : `Período ${item.periodoId}`
    const cargar = useCallback(async () => { setCargando(true); setError(''); try {
        const matriculas = await authorizedFetch(token => obtenerMatriculasPropias(token)); const propias = Array.isArray(matriculas) ? matriculas : []
        const seleccion = matricula ? propias.filter(item => String(item.id) === matricula) : propias
        setCursos(seleccion)
        const entradas = await Promise.all(seleccion.map(async item => [item.id, await authorizedFetch(token => obtenerNotasPropias(item.cursoId, item.grupoId, token))]))
        setNotas(Object.fromEntries(entradas))
    } catch (e) { const mensaje = e.message || 'No fue posible cargar tus notas.'; setError(mensaje); notify(mensaje, 'error') } finally { setCargando(false) } }, [authorizedFetch, notify, matricula])
    useEffect(() => { cargar() }, [cargar])
    return <section className="portal-page" aria-labelledby="mis-notas-title">
        <div className="page-heading">
            <p className="eyebrow">Portal estudiantil</p>
            <h1 id="mis-notas-title">Mis notas</h1>
            <p>Consulta tus rubros, notas y promedio.</p>
        </div>
        {matricula && <Link className="btn btn-soft" to="/estudiante/notas"
            onClick={() => { setAnio(''); setPeriodo('') }}>Ver todos los cursos</Link>}
        {error && <p className="status status-danger" role="alert">{error}</p>}
        {!cargando && !error && cursos.length > 0 && <div className="card-grid">
            <label className="field">Año
                <select value={anio} onChange={event => { setAnio(event.target.value); setPeriodo('') }}>
                    <option value="">Todos los años</option>
                    {anios.map(valor => <option key={valor} value={valor}>{valor}</option>)}
                </select>
            </label>
            <label className="field">Período
                <select value={periodo} onChange={event => setPeriodo(event.target.value)}>
                    <option value="">Todos los períodos</option>
                    {periodos.map(item => <option key={item.periodoId} value={item.periodoId}>
                        {etiquetaPeriodo(item)}
                    </option>)}
                </select>
            </label>
        </div>}
        {cargando && <p role="status">Cargando tus notas…</p>}
        {!cargando && !error && !cursos.length && <p role="status">
            {matricula ? 'La matrícula seleccionada no está disponible.' : 'No tienes cursos matriculados.'}
        </p>}
        {!cargando && !error && cursos.length > 0 && visibles.length === 0
            && <p role="status">No hay cursos que coincidan con los filtros.</p>}
        {!cargando && !error && visibles.length > 0 && <div className="card-grid">
            {visibles.map(item => {
                const lista = notas[item.id] || []
                const promedio = lista.reduce((total, nota) => total + Number(nota.nota || 0) * Number(nota.porcentaje || 0) / 100, 0)
                return <article className="card" key={item.id}>
                    <h2>{item.cursoNombre || 'Curso'} ({item.cursoId})</h2>
                    <p><strong>Período:</strong> {etiquetaPeriodo(item)}</p>
                    <p><strong>Promedio:</strong> {lista.length ? promedio.toFixed(2) : 'Sin notas'}</p>
                    {lista.length ? <ul>{lista.map(nota =>
                        <li key={nota.id}>{nota.rubro}: {nota.nota} ({nota.porcentaje}%)</li>
                    )}</ul> : <p>No hay notas registradas.</p>}
                </article>
            })}
        </div>}
    </section>
}
