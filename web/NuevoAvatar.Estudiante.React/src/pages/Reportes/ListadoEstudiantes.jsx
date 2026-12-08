import { useEffect, useState } from 'react'
import { TablaReporte } from './TablaReporte.jsx'

const columnas = [
    { titulo: 'ID de matrícula', valor: item => item.matriculaId },
    { titulo: 'Tipo', valor: item => item.tipoIdentificacion },
    { titulo: 'Identificación', valor: item => item.identificacion },
    { titulo: 'Nombre', valor: item => item.nombreCompleto },
    { titulo: 'Carrera', valor: item => item.carrera },
    { titulo: 'Curso', valor: item => item.curso },
    { titulo: 'Grupo', valor: item => item.grupo },
]
const ruta = '/gateway/mat/listadoestudiantes'

function opciones(filas, id, etiqueta) {
    return [...new Map(filas.map(fila => [fila[id], fila[etiqueta]])).entries()]
        .sort((a, b) => String(a[1]).localeCompare(String(b[1]), 'es', { numeric: true }))
}

export function ListadoEstudiantes({ cliente, auditarExportacion }) {
    const [periodos, setPeriodos] = useState([])
    const [periodo, setPeriodo] = useState('')
    const [carrera, setCarrera] = useState('')
    const [curso, setCurso] = useState('')
    const [grupo, setGrupo] = useState('')
    const [filas, setFilas] = useState(null)
    const [cargandoPeriodos, setCargandoPeriodos] = useState(true)
    const [cargando, setCargando] = useState(false)
    const [error, setError] = useState('')

    useEffect(() => {
        let vigente = true
        cliente.request(ruta + '/periodos')
            .then(datos => { if (vigente) setPeriodos(datos) })
            .catch(fallo => { if (vigente) setError(fallo.message) })
            .finally(() => { if (vigente) setCargandoPeriodos(false) })
        return () => { vigente = false }
    }, [cliente])

    async function consultar(evento) {
        evento.preventDefault()
        if (!periodo) return
        setCargando(true)
        setError('')
        setFilas(null)
        setCarrera('')
        setCurso('')
        setGrupo('')
        try {
            setFilas(await cliente.request(ruta + '?' + new URLSearchParams({ periodoId: periodo }), { cache: 'no-store' }))
        } catch (fallo) {
            setError(fallo.message)
        } finally {
            setCargando(false)
        }
    }

    const carreras = opciones(filas ?? [], 'carreraId', 'carrera')
    const deCarrera = (filas ?? []).filter(item => !carrera || String(item.carreraId) === carrera)
    const cursos = opciones(deCarrera, 'cursoId', 'curso')
    const delCurso = deCarrera.filter(item => !curso || String(item.cursoId) === curso)
    const grupos = opciones(delCurso, 'grupoId', 'grupo')
    const visibles = delCurso.filter(item => !grupo || String(item.grupoId) === grupo)

    return <section className="panel">
        <form className="filters" onSubmit={consultar}>
            <label className="field">Período
                <select value={periodo} onChange={evento => { setPeriodo(evento.target.value); setFilas(null) }}
                    required disabled={cargando || cargandoPeriodos}>
                    <option value="">Selecciona un período</option>
                    {periodos.map(item => <option key={item.id} value={item.id}>{item.anio} · {item.numero}</option>)}
                </select>
            </label>
            <button className="btn btn-primary" type="submit" disabled={!periodo || cargando}>Consultar listado</button>
        </form>
        {cargandoPeriodos && <p role="status">Cargando períodos…</p>}
        {!cargandoPeriodos && !error && !periodos.length && <p role="status">No hay períodos disponibles.</p>}
        {cargando && <p role="status">Cargando listado…</p>}
        {error && <p className="status status-danger" role="alert">{error}</p>}
        {filas && <>
            {filas.length > 0 && <div className="filters">
                <label className="field">Carrera
                    <select value={carrera} onChange={evento => { setCarrera(evento.target.value); setCurso(''); setGrupo('') }}>
                        <option value="">Todas las carreras</option>
                        {carreras.map(([id, nombre]) => <option key={id} value={id}>{nombre}</option>)}
                    </select>
                </label>
                <label className="field">Curso
                    <select value={curso} onChange={evento => { setCurso(evento.target.value); setGrupo('') }}>
                        <option value="">Todos los cursos</option>
                        {cursos.map(([id, nombre]) => <option key={id} value={id}>{nombre}</option>)}
                    </select>
                </label>
                <label className="field">Grupo
                    <select value={grupo} onChange={evento => setGrupo(evento.target.value)} disabled={!curso}>
                        <option value="">Todos los grupos</option>
                        {grupos.map(([id, numero]) => <option key={id} value={id}>{numero}</option>)}
                    </select>
                </label>
            </div>}
            <TablaReporte key={[carrera, curso, grupo].join('/')} titulo="Listado de estudiantes" columnas={columnas}
                filas={visibles} identificar={item => item.matriculaId} auditarExportacion={auditarExportacion} />
        </>}
    </section>
}
