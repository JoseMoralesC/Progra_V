import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { useAuth } from '../../context/AuthContext'
import { crearClienteAutenticado } from '../../services/api'
import { miMatriculaApi } from './mi-matricula-api'
import './mi-matricula.css'

const estadoInicial = { estado: 'loading', datos: [], error: '' }
const id = valor => String(valor ?? '')
const fecha = valor => valor ? String(valor).slice(0, 10) : '—'
const periodo = item => item?.anio !== null && item?.anio !== undefined
    && item?.numeroPeriodo !== null && item?.numeroPeriodo !== undefined
    ? `${item.anio}/${item.numeroPeriodo}`
    : item?.periodoId !== null && item?.periodoId !== undefined ? `Período #${item.periodoId}` : 'Período no informado'

function mensajeError(error, accion) {
    if (error?.status === 401 || error?.name === 'SessionExpiredError') return 'Tu sesión expiró. Inicia sesión nuevamente.'
    if (error?.status === 403) return 'Tu sesión no tiene permiso para realizar esta operación.'
    if (error?.status === 404) return error.message || 'El curso, grupo o período seleccionado ya no existe.'
    if (error?.status === 409) return error.message || 'Ya existe una matrícula activa para esa selección o el grupo alcanzó su cupo.'
    if (error?.status === 422) return error.message || 'La selección no cumple las reglas académicas vigentes.'
    if (error?.status === 503) return error.message || 'Un servicio requerido no está disponible. Inténtalo más tarde.'
    if (error?.status === 0) return `No fue posible conectar con el servicio para ${accion}`
    return error?.message || `No fue posible ${accion}. Inténtalo nuevamente.`
}

export default function MiMatricula() {
    const { authorizedFetch } = useAuth()
    const cliente = useMemo(() => crearClienteAutenticado(authorizedFetch), [authorizedFetch])
    const api = useMemo(() => miMatriculaApi(cliente), [cliente])
    const [opciones, setOpciones] = useState(estadoInicial)
    const [misMatriculas, setMisMatriculas] = useState(estadoInicial)
    const [busquedaCurso, setBusquedaCurso] = useState('')
    const [cursoId, setCursoId] = useState('')
    const [grupoId, setGrupoId] = useState('')
    const [paso, setPaso] = useState('seleccion')
    const [enviando, setEnviando] = useState(false)
    const [error, setError] = useState('')
    const [registroCreado, setRegistroCreado] = useState(null)
    const [estadoVerificacion, setEstadoVerificacion] = useState('')
    const [errorVerificacion, setErrorVerificacion] = useState('')
    const [envioIncierto, setEnvioIncierto] = useState(null)
    const [consultaPrevia, setConsultaPrevia] = useState('')
    const montado = useRef(false)
    const secuencias = useRef({ opciones: 0, propias: 0 })
    const envioEnCurso = useRef(false)

    const cargarOpciones = useCallback(async () => {
        const secuencia = ++secuencias.current.opciones
        setOpciones(actual => ({ ...actual, estado: 'loading', error: '' }))
        try {
            const datos = await api.opciones()
            if (!Array.isArray(datos)) throw new Error('El servicio devolvió una lista de opciones inválida.')
            if (!montado.current || secuencia !== secuencias.current.opciones) return
            setOpciones({ estado: 'success', datos, error: '' })
        } catch (fallo) {
            if (!montado.current || secuencia !== secuencias.current.opciones) return
            setOpciones(actual => ({ ...actual, estado: 'error', error: mensajeError(fallo, 'cargar los cursos y grupos disponibles.') }))
        }
    }, [api])

    const cargarMisMatriculas = useCallback(async () => {
        const secuencia = ++secuencias.current.propias
        setMisMatriculas(actual => ({ ...actual, estado: 'loading', error: '' }))
        try {
            const datos = await api.propias()
            if (!Array.isArray(datos)) throw new Error('El servicio devolvió una lista de matrículas inválida.')
            if (!montado.current || secuencia !== secuencias.current.propias) return { error: 'La consulta dejó de estar vigente.' }
            setMisMatriculas({ estado: 'success', datos, error: '' })
            return { datos }
        } catch (fallo) {
            const mensaje = mensajeError(fallo, 'consultar tus matrículas.')
            if (montado.current && secuencia === secuencias.current.propias) {
                setMisMatriculas(actual => ({ ...actual, estado: 'error', error: mensaje }))
            }
            return { error: mensaje }
        }
    }, [api])

    useEffect(() => {
        montado.current = true
        cargarOpciones()
        cargarMisMatriculas()
        return () => {
            montado.current = false
            secuencias.current.opciones += 1
            secuencias.current.propias += 1
        }
    }, [cargarMisMatriculas, cargarOpciones])

    const cursos = useMemo(() => {
        const porId = new Map()
        opciones.datos.forEach(item => {
            if (item?.cursoId !== null && item?.cursoId !== undefined && item?.cursoNombre) {
                porId.set(id(item.cursoId), { cursoId: item.cursoId, cursoNombre: item.cursoNombre })
            }
        })
        return [...porId.values()].sort((a, b) => a.cursoNombre.localeCompare(b.cursoNombre, 'es'))
    }, [opciones.datos])

    const cursosFiltrados = useMemo(() => {
        const texto = busquedaCurso.trim().toLocaleLowerCase('es')
        const coincidencias = cursos.filter(item => item.cursoNombre.toLocaleLowerCase('es').includes(texto))
        const seleccionado = cursos.find(item => id(item.cursoId) === cursoId)
        return seleccionado && !coincidencias.some(item => id(item.cursoId) === cursoId)
            ? [seleccionado, ...coincidencias] : coincidencias
    }, [busquedaCurso, cursoId, cursos])

    const grupos = useMemo(() => opciones.datos.filter(item => id(item?.cursoId) === cursoId), [cursoId, opciones.datos])
    const cursoSeleccionado = cursos.find(item => id(item.cursoId) === cursoId)
    const grupoSeleccionado = grupos.find(item => id(item.grupoId) === grupoId)
    const gruposPorId = useMemo(() => new Map(opciones.datos.map(item => [id(item.grupoId), item])), [opciones.datos])

    function elegirCurso(valor) {
        setCursoId(valor)
        setGrupoId('')
        setPaso('seleccion')
        setError('')
        setEnvioIncierto(null)
        setConsultaPrevia('')
    }

    function elegirGrupo(valor) {
        setGrupoId(valor)
        setError('')
        setEnvioIncierto(null)
        setConsultaPrevia('')
    }

    function revisarSeleccion() {
        if (opciones.estado !== 'success' || !cursoSeleccionado || !grupoSeleccionado) {
            setError('Selecciona un curso y uno de sus grupos disponibles antes de continuar.')
            return
        }
        setError('')
        setPaso('confirmacion')
    }

    function matriculaActivaEncontrada(datos, seleccion) {
        return datos.some(item => id(item.cursoId) === id(seleccion.cursoId)
            && id(item.grupoId) === id(seleccion.grupoId)
            && String(item.estado || '').trim().toLocaleUpperCase('es') === 'ACTIVA')
    }

    async function verificarCreacion(creada) {
        setEstadoVerificacion('loading')
        setErrorVerificacion('')
        const consulta = await cargarMisMatriculas()
        if (consulta.error) {
            setEstadoVerificacion('error')
            setErrorVerificacion(consulta.error)
            return
        }
        const idCreada = creada?.id
        if (idCreada !== null && idCreada !== undefined && consulta.datos.some(item => id(item.id) === id(idCreada))) {
            setEstadoVerificacion('verified')
            return
        }
        setEstadoVerificacion('error')
        setErrorVerificacion('La consulta respondió, pero no confirmó la matrícula devuelta por el POST. No se repetirá el registro; vuelve a consultar.')
    }

    async function confirmarMatricula(evento) {
        evento.preventDefault()
        if (envioEnCurso.current || enviando || registroCreado || !cursoSeleccionado || !grupoSeleccionado) return
        if (envioIncierto && consultaPrevia !== 'sin-coincidencia') {
            setError('Consulta primero tus matrículas. No enviaremos de nuevo una solicitud cuyo resultado es incierto.')
            return
        }
        envioEnCurso.current = true
        setEnviando(true)
        setError('')
        try {
            const creada = await api.registrar({
                cursoId: Number(grupoSeleccionado.cursoId),
                grupoId: Number(grupoSeleccionado.grupoId)
            })
            setRegistroCreado(creada)
            setEnvioIncierto(null)
            setConsultaPrevia('')
            setEstadoVerificacion('loading')
            await verificarCreacion(creada)
        } catch (fallo) {
            const mensaje = mensajeError(fallo, 'consultar tus matrículas antes de decidir si vuelves a intentar.')
            if (fallo?.status === 0) {
                setEnvioIncierto({ cursoId, grupoId })
                setConsultaPrevia('')
                setError('La conexión se interrumpió y no sabemos si el servidor completó el registro. Consulta tus matrículas antes de decidir si vuelves a enviar el POST.')
            } else {
                setError(mensaje)
                if (fallo?.status === 409) cargarMisMatriculas()
            }
        } finally {
            envioEnCurso.current = false
            if (montado.current) setEnviando(false)
        }
    }

    async function consultarAntesDeReintentar() {
        if (!envioIncierto) return
        setConsultaPrevia('loading')
        setError('')
        const consulta = await cargarMisMatriculas()
        if (consulta.error) {
            setConsultaPrevia('error')
            setError(`No se pudo comprobar el resultado. No repitas el POST todavía. ${consulta.error}`)
            return
        }
        if (matriculaActivaEncontrada(consulta.datos, envioIncierto)) {
            setConsultaPrevia('encontrada')
            setError('Ya aparece una matrícula activa para ese curso y grupo. La consulta no permite atribuirla a esta solicitud, así que no se repetirá el POST.')
            return
        }
        setConsultaPrevia('sin-coincidencia')
        setPaso('confirmacion')
        setError('La consulta no encontró una matrícula activa para esa selección. Revisa el resumen antes de decidir si deseas enviar una nueva solicitud.')
    }

    async function actualizarConsulta() {
        if (registroCreado) await verificarCreacion(registroCreado)
        else await cargarMisMatriculas()
    }

    function iniciarOtraMatricula() {
        setRegistroCreado(null)
        setEstadoVerificacion('')
        setErrorVerificacion('')
        setCursoId('')
        setGrupoId('')
        setBusquedaCurso('')
        setPaso('seleccion')
        setError('')
        setEnvioIncierto(null)
        setConsultaPrevia('')
    }

    function cambiarSeleccionTrasConsulta() {
        setEnvioIncierto(null)
        setConsultaPrevia('')
        setCursoId('')
        setGrupoId('')
        setPaso('seleccion')
        setError('')
    }

    return (
        <div className="mi-matricula">
            <section className="page-head">
                <div><h2>Mi matrícula</h2><p className="subtitle">Elige un curso y un grupo de período activo; el servidor valida y registra tu matrícula.</p></div>
                {!registroCreado && <span className="mi-matricula-paso">{paso === 'seleccion' ? 'Selecciona curso y grupo' : 'Revisa y confirma'}</span>}
            </section>

            {opciones.estado === 'error' && <section className="panel" role="alert">
                <h3>No se pudieron cargar las opciones</h3><p>{opciones.error}</p>
                <button type="button" className="btn btn-soft" onClick={cargarOpciones}>Reintentar opciones</button>
            </section>}
            {opciones.estado === 'loading' && <section className="panel" role="status" aria-busy="true">Cargando cursos y grupos disponibles…</section>}

            {opciones.estado === 'success' && !registroCreado && <>
                {paso === 'seleccion' ? <section className="panel mi-matricula-seleccion" aria-labelledby="mi-matricula-seleccion-titulo">
                    <div><h3 id="mi-matricula-seleccion-titulo">Selecciona curso y grupo</h3>
                        <p className="subtitle">Las opciones son grupos asociados por el servidor a períodos activos.</p></div>
                    {!cursos.length ? <p className="empty" role="status">No hay cursos con grupos disponibles para matrícula.</p> : <>
                        <label className="field" htmlFor="mi-matricula-buscar-curso">Buscar curso
                            <input id="mi-matricula-buscar-curso" type="search" value={busquedaCurso}
                                disabled={Boolean(envioIncierto)} onChange={evento => setBusquedaCurso(evento.target.value)} placeholder="Nombre del curso" />
                        </label>
                        <label className="field" htmlFor="mi-matricula-curso">Curso
                            <select id="mi-matricula-curso" value={cursoId} disabled={Boolean(envioIncierto)} onChange={evento => elegirCurso(evento.target.value)}>
                                <option value="">Selecciona un curso</option>
                                {cursosFiltrados.map(item => <option key={item.cursoId} value={id(item.cursoId)}>{item.cursoNombre}</option>)}
                            </select>
                        </label>
                        {cursoId && grupos.length === 0 && <p className="empty" role="status">Este curso no tiene grupos disponibles.</p>}
                        {Boolean(grupos.length) && <div className="mi-matricula-grupos" role="group" aria-label={`Grupos para ${cursoSeleccionado?.cursoNombre}`}>
                            {grupos.map(item => {
                                const seleccionado = grupoId === id(item.grupoId)
                                return <button type="button" key={item.grupoId} className={`mi-matricula-grupo${seleccionado ? ' seleccionado' : ''}`}
                                    aria-pressed={seleccionado} disabled={Boolean(envioIncierto)} onClick={() => elegirGrupo(id(item.grupoId))}>
                                    <span className="mi-matricula-grupo-titulo">Grupo {item.numeroGrupo}</span>
                                    <span><strong>Profesor:</strong> {item.profesorNombre || 'No informado'}</span>
                                    <span><strong>Horario:</strong> {item.horario || 'No informado'}</span>
                                    <span><strong>Período:</strong> {periodo(item)}</span>
                                    <span><strong>Fechas:</strong> {fecha(item.fechaInicio)} al {fecha(item.fechaFin)}</span>
                                    {item.cupo !== null && item.cupo !== undefined && <span><strong>Cupo informado:</strong> {item.cupo}</span>}
                                </button>
                            })}
                        </div>}
                    </>}
                    {error && <p className="mi-matricula-error" role="alert">{error}</p>}
                    {envioIncierto && <div className="mi-matricula-aviso" role="alert">
                        <p>La respuesta del POST fue incierta. No se reintentará automáticamente.</p>
                        <button type="button" className="btn btn-soft" disabled={consultaPrevia === 'loading'} onClick={consultarAntesDeReintentar}>
                            {consultaPrevia === 'loading' ? 'Consultando…' : 'Consultar mis matrículas antes de reintentar'}
                        </button>
                        {consultaPrevia === 'encontrada' && <p>La lista ya contiene una matrícula activa coincidente; verifica el registro mostrado abajo.</p>}
                        {consultaPrevia === 'encontrada' && <button type="button" className="btn btn-soft" onClick={cambiarSeleccionTrasConsulta}>
                            Elegir otra selección
                        </button>}
                    </div>}
                    <div className="mi-matricula-acciones">
                        <button type="button" className="btn btn-primary" disabled={!cursoSeleccionado || !grupoSeleccionado || Boolean(envioIncierto)} onClick={revisarSeleccion}>
                            Revisar resumen
                        </button>
                    </div>
                </section> : <section className="panel" aria-labelledby="mi-matricula-confirmacion-titulo">
                    <h3 id="mi-matricula-confirmacion-titulo">Confirma tu matrícula</h3>
                    <p className="subtitle">El período, la correspondencia del grupo, los duplicados y el cupo se validan nuevamente en el servidor.</p>
                    <dl className="mi-matricula-resumen">
                        <dt>Curso</dt><dd>{cursoSeleccionado?.cursoNombre}</dd>
                        <dt>Grupo</dt><dd>{grupoSeleccionado?.numeroGrupo}</dd>
                        <dt>Profesor</dt><dd>{grupoSeleccionado?.profesorNombre || 'No informado'}</dd>
                        <dt>Horario</dt><dd>{grupoSeleccionado?.horario || 'No informado'}</dd>
                        <dt>Período</dt><dd>{periodo(grupoSeleccionado)}</dd>
                        <dt>Fechas</dt><dd>{fecha(grupoSeleccionado?.fechaInicio)} al {fecha(grupoSeleccionado?.fechaFin)}</dd>
                        {grupoSeleccionado?.cupo !== null && grupoSeleccionado?.cupo !== undefined && <><dt>Cupo informado</dt><dd>{grupoSeleccionado.cupo} (capacidad máxima; no indica espacios disponibles)</dd></>}
                    </dl>
                    {error && <p className="mi-matricula-error" role="alert">{error}</p>}
                    <form className="mi-matricula-acciones" onSubmit={confirmarMatricula}>
                        <button type="button" className="btn btn-soft" disabled={enviando} onClick={() => { setPaso('seleccion'); setError('') }}>Volver a la selección</button>
                        <button type="submit" className="btn btn-primary" disabled={enviando || Boolean(registroCreado)}>
                            {enviando ? 'Registrando…' : envioIncierto ? 'Reintentar después de consultar' : 'Confirmar matrícula'}
                        </button>
                    </form>
                </section>}
            </>}

            {registroCreado && <section className="panel mi-matricula-resultado" role="status" aria-live="polite">
                <h3>{estadoVerificacion === 'verified' ? 'Matrícula registrada y consultada' : 'Respuesta de matrícula recibida'}</h3>
                <p>El servidor devolvió {registroCreado.id !== null && registroCreado.id !== undefined ? `la matrícula #${registroCreado.id}` : 'una respuesta de creación'}.
                    {' '}Estado: <strong>{registroCreado.estado || 'No informado'}</strong>.</p>
                {estadoVerificacion === 'loading' && <p>Consultando la lista propia para verificar el estado persistido…</p>}
                {estadoVerificacion === 'verified' && <p>La matrícula aparece en la consulta posterior de tus registros.</p>}
                {estadoVerificacion === 'error' && <div className="mi-matricula-error" role="alert"><p>{errorVerificacion}</p>
                    <button type="button" className="btn btn-soft" disabled={misMatriculas.estado === 'loading'} onClick={actualizarConsulta}>Volver a consultar mis matrículas</button></div>}
                {estadoVerificacion === 'verified' && <button type="button" className="btn btn-primary" onClick={iniciarOtraMatricula}>Iniciar otra matrícula</button>}
            </section>}

            <section className="panel mi-matricula-listado" aria-labelledby="mi-matricula-listado-titulo">
                <div className="mi-matricula-listado-encabezado"><div><h3 id="mi-matricula-listado-titulo">Mis matrículas</h3>
                    <p className="subtitle">Registros devueltos por la consulta asociada a tu sesión.</p></div>
                    <button type="button" className="btn btn-soft" disabled={misMatriculas.estado === 'loading'} onClick={actualizarConsulta}>
                        {misMatriculas.estado === 'loading' ? 'Actualizando…' : 'Actualizar consulta'}
                    </button></div>
                {misMatriculas.estado === 'loading' && <p role="status" aria-busy="true">Consultando tus matrículas…</p>}
                {misMatriculas.estado === 'error' && <div className="mi-matricula-error" role="alert"><p>{misMatriculas.error}</p>
                    <button type="button" className="btn btn-soft" onClick={actualizarConsulta}>Reintentar consulta</button></div>}
                {misMatriculas.estado === 'success' && misMatriculas.datos.length === 0 && <p className="empty" role="status">Aún no tienes matrículas registradas.</p>}
                {misMatriculas.estado === 'success' && misMatriculas.datos.length > 0 && <div className="mi-matricula-registros">
                    {misMatriculas.datos.map(item => {
                        const opcion = gruposPorId.get(id(item.grupoId))
                        const opcionCoincidente = opcion && id(opcion.cursoId) === id(item.cursoId)
                            && id(opcion.periodoId) === id(item.periodoId)
                        const cursoNombre = opcionCoincidente ? opcion.cursoNombre : `Curso #${item.cursoId}`
                        const grupoNombre = opcionCoincidente ? `Grupo ${opcion.numeroGrupo}` : `Grupo #${item.grupoId}`
                        const periodoNombre = opcionCoincidente ? periodo(opcion) : `Período #${item.periodoId}`
                        return <article className="mi-matricula-registro" key={item.id ?? `${item.cursoId}-${item.grupoId}-${item.fechaMatricula}`}>
                            <h4>{cursoNombre}</h4>
                            <dl>
                                <dt>Grupo</dt><dd>{grupoNombre}</dd>
                                <dt>Periodo</dt><dd>{periodoNombre}</dd>
                                <dt>Estado</dt><dd>{item.estado || 'No informado'}</dd>
                                <dt>Fecha de matrícula</dt><dd>{fecha(item.fechaMatricula)}</dd>
                                {item.id !== null && item.id !== undefined && <><dt>Identificador</dt><dd>#{item.id}</dd></>}
                            </dl>
                        </article>
                    })}
                </div>}
            </section>
        </div>
    )
}
