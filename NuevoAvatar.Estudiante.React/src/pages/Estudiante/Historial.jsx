import { useEffect, useState } from 'react'
import { Link, useSearchParams } from 'react-router-dom'
import { useAuth } from '../../context/AuthContext'
import { obtenerHistorialPropio } from '../../services/api'

export default function Historial() {
    const { authorizedFetch } = useAuth()
    const [parametros] = useSearchParams()
    const matricula = parametros.get('matricula')
    const [items, setItems] = useState([])
    const [anio, setAnio] = useState('')
    const [periodo, setPeriodo] = useState('')
    const [orden, setOrden] = useState('reciente')
    const [error, setError] = useState('')
    const [cargando, setCargando] = useState(true)

    useEffect(() => {
        let vigente = true
        authorizedFetch(obtenerHistorialPropio)
            .then(datos => {
                if (!vigente) return
                setItems(Array.isArray(datos) ? datos : [])
                setError('')
            })
            .catch(fallo => {
                if (vigente) setError(fallo.message || 'No fue posible cargar tu historial.')
            })
            .finally(() => {
                if (vigente) setCargando(false)
            })
        return () => { vigente = false }
    }, [authorizedFetch])

    const anios = [...new Set(items.map(item => item.anio).filter(valor => valor != null))]
        .sort((a, b) => b - a)
    const delAnio = items.filter(item => !anio || String(item.anio) === anio)
    const periodos = [...new Map(delAnio.filter(item => item.periodoId != null)
        .map(item => [item.periodoId, item])).values()]
        .sort((a, b) => b.anio - a.anio || b.numeroPeriodo - a.numeroPeriodo || b.periodoId - a.periodoId)
    const visibles = delAnio.filter(item =>
        matricula ? String(item.matriculaId) === matricula : !periodo || String(item.periodoId) === periodo
    ).sort((a, b) => orden === 'curso'
        ? (a.nombreCurso ?? '').localeCompare(b.nombreCurso ?? '', 'es') || b.periodoId - a.periodoId
        : b.anio - a.anio || b.numeroPeriodo - a.numeroPeriodo || b.periodoId - a.periodoId || b.matriculaId - a.matriculaId)

    return <section className="portal-page" aria-labelledby="historial-title">
        <div className="page-heading">
            <h1 id="historial-title">Mi historial académico</h1>
        </div>
        {matricula && <Link className="btn btn-soft" to="/estudiante/historial">Ver todo el historial</Link>}
        {cargando ? <p role="status">Cargando historial…</p> : error
            ? <p className="status status-danger" role="alert">{error}</p>
            : <>
                {!matricula && items.length > 0 && <div className="card-grid">
                    <label className="field">Año
                        <select value={anio} onChange={event => { setAnio(event.target.value); setPeriodo('') }}>
                            <option value="">Todos los años</option>
                            {anios.map(valor => <option key={valor}>{valor}</option>)}
                        </select>
                    </label>
                    <label className="field">Período
                        <select value={periodo} onChange={event => setPeriodo(event.target.value)}>
                            <option value="">Todos los períodos</option>
                            {periodos.map(item => <option key={item.periodoId} value={item.periodoId}>
                                {item.anio ? `${item.anio} · ${item.numeroPeriodo}` : item.periodoId}
                            </option>)}
                        </select>
                    </label>
                    <label className="field">Orden
                        <select value={orden} onChange={event => setOrden(event.target.value)}>
                            <option value="reciente">Período más reciente</option>
                            <option value="curso">Nombre del curso</option>
                        </select>
                    </label>
                </div>}
                {visibles.length ? <div className="card-grid" aria-label="Historial académico">
                    {visibles.map((item, indice) => <article className="card" key={item.matriculaId ?? indice}>
                        <h2>{item.nombreCurso || `Curso ${item.codigoCurso}`}</h2>
                        <p><strong>Código:</strong> {item.codigoCurso}</p>
                        {item.periodoId != null && <p><strong>Período:</strong> {item.anio ? `${item.anio} · ${item.numeroPeriodo}` : item.periodoId}</p>}
                        <p><strong>Promedio:</strong> {item.promedio == null ? 'Sin calificación' : Number(item.promedio).toFixed(2)}</p>
                    </article>)}
                </div> : <p className="status" role="status">
                    {matricula || periodo || anio ? 'No hay registros para la selección.' : 'No hay registros académicos para mostrar.'}
                </p>}
            </>}
    </section>
}
