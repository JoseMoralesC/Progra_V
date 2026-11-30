import { useCallback, useEffect, useState } from 'react'
import { useAuth } from '../../context/AuthContext'
import { useNotifications } from '../../context/NotificationContext'
import { obtenerHistorialPropio } from '../../services/api'

export default function Historial() {
    const { authorizedFetch } = useAuth(); const { notify } = useNotifications(); const [items, setItems] = useState([]); const [error, setError] = useState(''); const [cargando, setCargando] = useState(true)
    const cargar = useCallback(async () => { setCargando(true); setError(''); try { const datos = await authorizedFetch(obtenerHistorialPropio); setItems(Array.isArray(datos) ? datos : []) } catch (e) { const mensaje = e.message || 'No fue posible cargar tu historial.'; setError(mensaje); notify(mensaje, 'error') } finally { setCargando(false) } }, [authorizedFetch, notify])
    useEffect(() => { cargar() }, [cargar])
    return <section className="portal-page" aria-labelledby="historial-title"><div className="page-heading"><p className="eyebrow">Portal estudiantil</p><h1 id="historial-title">Mi historial académico</h1><p>Consulta tus cursos y promedios acumulados.</p></div>{error && <p className="status status-danger" role="alert">{error}</p>}{cargando ? <p role="status">Cargando historial…</p> : !items.length ? <p className="status" role="status">No hay registros académicos para mostrar.</p> : <div className="card-grid" aria-label="Historial académico">{items.map(item => <article className="card" key={item.codigoCurso}><h2>{item.nombreCurso || `Curso ${item.codigoCurso}`}</h2><p><strong>Promedio:</strong> {Number(item.promedio || 0).toFixed(2)}</p></article>)}</div>}</section>
}
