import { useEffect, useState } from 'react'
import { TablaReporte } from './TablaReporte.jsx'

const columnas = [
    { titulo: 'Código', valor: item => item.codigoCurso },
    { titulo: 'Curso', valor: item => item.nombreCurso },
    { titulo: 'Año', valor: item => item.anio },
    { titulo: 'Período', valor: item => item.numeroPeriodo ?? item.periodoId },
    { titulo: 'Promedio', valor: item => item.promedio == null ? null : Number(item.promedio).toFixed(2) },
]
const ruta = '/gateway/mat/historialacademico'

export function HistorialAdministrativo({ cliente, auditarExportacion, esProfesor }) {
    const [tipo, setTipo] = useState('')
    const [identificacion, setIdentificacion] = useState('')
    const [anio, setAnio] = useState('')
    const [periodo, setPeriodo] = useState('')
    const [filas, setFilas] = useState(null)
    const [cargando, setCargando] = useState(false)
    const [error, setError] = useState('')
    const [alumnos, setAlumnos] = useState(null)
    const [errorAlumnos, setErrorAlumnos] = useState('')
    const [intento, setIntento] = useState(0)

    useEffect(() => {
        if (!esProfesor) return
        let vigente = true
        setAlumnos(null)
        setErrorAlumnos('')
        cliente.request(ruta + '/alumnos', { cache: 'no-store' })
            .then(datos => { if (vigente) setAlumnos(datos) })
            .catch(fallo => { if (vigente) setErrorAlumnos(fallo.message) })
        return () => { vigente = false }
    }, [cliente, esProfesor, intento])

    const tipos = [...new Set(alumnos?.map(alumno => alumno.tipoIdentificacion))]
    const alumnosDelTipo = alumnos?.filter(alumno => alumno.tipoIdentificacion === tipo) ?? []

    async function consultar(evento) {
        evento.preventDefault()
        if (!tipo.trim() || !identificacion.trim()) return
        setCargando(true)
        setError('')
        setFilas(null)
        setAnio('')
        setPeriodo('')
        try {
            const parametros = new URLSearchParams({ tipoIdentificacion: tipo.trim(), identificacion: identificacion.trim() })
            setFilas(await cliente.request(ruta + '?' + parametros, { cache: 'no-store' }))
        } catch (fallo) {
            setError(fallo.message)
        } finally {
            setCargando(false)
        }
    }

    const anios = [...new Set(filas?.map(item => item.anio).filter(valor => valor != null))].sort((a, b) => b - a)
    const delAnio = filas?.filter(item => !anio || String(item.anio) === anio)
    const periodos = [...new Map(delAnio?.map(item => [item.periodoId, item])).values()]
    const visibles = delAnio?.filter(item => !periodo || String(item.periodoId) === periodo)

    return <section className="panel">
        <form className="filters" onSubmit={consultar}>
            <label className="field">Tipo de identificación
                {esProfesor ? <select value={tipo} disabled={cargando || !alumnos?.length} required
                    onChange={evento => { setTipo(evento.target.value); setIdentificacion(''); setFilas(null); setError('') }}>
                    <option value="">Seleccioná un tipo</option>
                    {tipos.map(valor => <option key={valor}>{valor}</option>)}
                </select> : <input value={tipo} onChange={evento => setTipo(evento.target.value)} required />}
            </label>
            <label className="field">Identificación
                {esProfesor ? <select value={identificacion} disabled={cargando || !alumnosDelTipo.length} required
                    onChange={evento => { setIdentificacion(evento.target.value); setFilas(null); setError('') }}>
                    <option value="">Seleccioná un alumno</option>
                    {alumnosDelTipo.map(alumno => <option key={alumno.identificacion} value={alumno.identificacion}>
                        {alumno.nombre} · {alumno.identificacion}
                    </option>)}
                </select> : <input value={identificacion} onChange={evento => setIdentificacion(evento.target.value)} required />}
            </label>
            <button className="btn btn-primary" type="submit" disabled={cargando || !tipo || !identificacion}>Consultar historial</button>
        </form>
        {esProfesor && !alumnos && !errorAlumnos && <p role="status">Cargando alumnos asignados…</p>}
        {esProfesor && alumnos?.length === 0 && <p role="status">No hay alumnos con matrícula activa en tus grupos.</p>}
        {esProfesor && errorAlumnos && <p role="alert">{errorAlumnos}{' '}
            <button type="button" onClick={() => setIntento(valor => valor + 1)}>Reintentar</button>
        </p>}
        {cargando && <p role="status">Cargando historial…</p>}
        {error && <p className="status status-danger" role="alert">{error}</p>}
        {filas && <>
            {filas.length > 0 && <div className="filters">
                <label className="field">Año
                    <select value={anio} onChange={evento => { setAnio(evento.target.value); setPeriodo('') }}>
                        <option value="">Todos los años</option>
                        {anios.map(valor => <option key={valor}>{valor}</option>)}
                    </select>
                </label>
                <label className="field">Período
                    <select value={periodo} onChange={evento => setPeriodo(evento.target.value)}>
                        <option value="">Todos los períodos</option>
                        {periodos.map(item => <option key={item.periodoId} value={item.periodoId}>
                            {item.anio ? item.anio + ' · ' + item.numeroPeriodo : item.periodoId}
                        </option>)}
                    </select>
                </label>
            </div>}
            <TablaReporte key={anio + '/' + periodo} titulo="Historial académico" columnas={columnas}
                filas={visibles} identificar={item => item.matriculaId} auditarExportacion={auditarExportacion} />
        </>}
    </section>
}
