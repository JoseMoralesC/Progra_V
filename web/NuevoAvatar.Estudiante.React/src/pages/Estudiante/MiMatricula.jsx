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

function clasificarConflicto409(error) {
    const texto = String(error?.message || '').toLocaleLowerCase('es').normalize('NFD').replace(/[\u0300-\u036f]/g, '')
    if (/(duplicad|matriculas? activas?|matriculas? existentes?|ya existe|ya esta matriculad)/.test(texto)) return 'duplicidad'
    if (texto.includes('cupo') || texto.includes('capacidad')) return 'cupo'
    return 'desconocido'
}

function claveMatricula(seleccion) {
    return [seleccion?.cursoId, seleccion?.grupoId, seleccion?.periodoId].map(id).join('|')
}

function matriculaActivaEncontrada(datos, seleccion) {
    return datos.some(item => id(item.cursoId) === id(seleccion.cursoId)
        && id(item.grupoId) === id(seleccion.grupoId)
        && id(item.periodoId) === id(seleccion.periodoId)
        && String(item.estado || '').trim().toLocaleUpperCase('es') === 'ACTIVA')
}

function mensajeError(error, accion) {
    if (error?.status === 401 || error?.name === 'SessionExpiredError') return 'Tu sesión expiró. Inicia sesión nuevamente.'
    if (error?.status === 403) return 'Tu sesión no tiene permiso para realizar esta operación.'
    if (error?.status === 404) return error.message || 'No encontramos el curso, grupo o período seleccionado.'
    if (error?.status === 409) return error.message || 'La combinación no está disponible. Elige otro grupo.'
    if (error?.status === 422) return error.message || 'No se pudo completar la matrícula con la selección indicada.'
    if (error?.status === 503) return error.message || 'No podemos completar la operación ahora. Inténtalo más tarde.'
    if (error?.status === 0) return `No pudimos conectar para ${accion}`
    return error?.message || `No fue posible ${accion}. Inténtalo nuevamente.`
}

export default function MiMatricula() {
    const { authorizedFetch } = useAuth()
    const cliente = useMemo(() => crearClienteAutenticado(authorizedFetch), [authorizedFetch])
    const api = useMemo(() => miMatriculaApi(cliente), [cliente])
    const [opciones, setOpciones] = useState(estadoInicial)
    const [misMatriculas, setMisMatriculas] = useState(estadoInicial)
    const [cursoId, setCursoId] = useState('')
    const [grupoId, setGrupoId] = useState('')
    const [paso, setPaso] = useState('seleccion')
    const [enviando, setEnviando] = useState(false)
    const [error, setError] = useState('')
    const [registroCreado, setRegistroCreado] = useState(null)
    const [estadoVerificacion, setEstadoVerificacion] = useState('')
    const [errorVerificacion, setErrorVerificacion] = useState('')
    const [enviosInciertos, setEnviosInciertos] = useState({})
    const [bloqueos409, setBloqueos409] = useState({})
    const montado = useRef(false)
    const secuencias = useRef({ opciones: 0, propias: 0 })
    const envioEnCurso = useRef(false)

    const cargarOpciones = useCallback(async () => {
        const secuencia = ++secuencias.current.opciones
        setOpciones(actual => ({ ...actual, estado: 'loading', error: '' }))
        try {
            const datos = await api.opciones()
            if (!Array.isArray(datos)) throw new Error('No pudimos cargar los cursos y grupos disponibles.')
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
            if (!Array.isArray(datos)) throw new Error('No pudimos cargar tus matrículas.')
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

    const grupos = useMemo(() => opciones.datos.filter(item => id(item?.cursoId) === cursoId), [cursoId, opciones.datos])
    const cursoSeleccionado = cursos.find(item => id(item.cursoId) === cursoId)
    const grupoSeleccionado = grupos.find(item => id(item.grupoId) === grupoId)
    const seleccionActual = grupoSeleccionado ? { cursoId: grupoSeleccionado.cursoId, grupoId: grupoSeleccionado.grupoId, periodoId: grupoSeleccionado.periodoId } : null
    const claveSeleccionActual = seleccionActual ? claveMatricula(seleccionActual) : ''
    const incertidumbreActual = claveSeleccionActual ? enviosInciertos[claveSeleccionActual] : null
    const matriculaActivaSeleccionada = Boolean(seleccionActual && (
        matriculaActivaEncontrada(misMatriculas.datos, seleccionActual) || bloqueos409[claveSeleccionActual] === 'duplicidad'
    ))
    const cupoAgotadoSeleccionado = bloqueos409[claveSeleccionActual] === 'cupo'
    const conflicto409Desconocido = bloqueos409[claveSeleccionActual] === 'desconocido'
    const gruposPorId = useMemo(() => new Map(opciones.datos.map(item => [id(item.grupoId), item])), [opciones.datos])

    function guardarBloqueo409(seleccion, tipo) {
        setBloqueos409(actual => ({ ...actual, [claveMatricula(seleccion)]: tipo }))
    }

    function elegirCurso(valor) {
        setCursoId(valor)
        setGrupoId('')
        setPaso('seleccion')
        setError('')
    }

    function elegirGrupo(valor) {
        setGrupoId(valor)
        setError('')
    }

    function revisarSeleccion() {
        if (misMatriculas.estado === 'loading') {
            setError('Espera a que termine la consulta de tus matrículas antes de continuar.')
            return
        }
        if (opciones.estado !== 'success' || !cursoSeleccionado || !grupoSeleccionado) {
            setError('Selecciona un curso y uno de sus grupos disponibles antes de continuar.')
            return
        }
        if (matriculaActivaSeleccionada || cupoAgotadoSeleccionado || conflicto409Desconocido) {
            setError(matriculaActivaSeleccionada
                ? 'Ya tienes una matrícula activa para este curso, grupo y período. Selecciona otra combinación.'
                : cupoAgotadoSeleccionado
                    ? 'Este grupo alcanzó el cupo máximo. Selecciona otro grupo.'
                    : 'Esta combinación quedó bloqueada porque no se pudo identificar la causa del conflicto. Selecciona otra opción.')
            return
        }
        if (incertidumbreActual && incertidumbreActual.estado !== 'sin-coincidencia') {
            setError('Consulta tus matrículas para esta combinación antes de continuar; no se volverá a enviar mientras el resultado siga incierto.')
            return
        }
        setError('')
        setPaso('confirmacion')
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
        setErrorVerificacion('Todavía no encontramos la matrícula en tu lista. No la enviaremos otra vez; actualiza la consulta para comprobarla.')
    }

    async function confirmarMatricula(evento) {
        evento.preventDefault()
        if (envioEnCurso.current || enviando || misMatriculas.estado === 'loading' || registroCreado || !cursoSeleccionado || !grupoSeleccionado) return
        if (matriculaActivaSeleccionada || cupoAgotadoSeleccionado || conflicto409Desconocido) {
            setPaso('seleccion')
            setError(matriculaActivaSeleccionada
                ? 'Ya tienes una matrícula activa para este curso, grupo y período. Selecciona otra combinación.'
                : cupoAgotadoSeleccionado
                    ? 'Este grupo alcanzó el cupo máximo. Selecciona otro grupo.'
                    : 'Esta combinación quedó bloqueada porque no se pudo identificar la causa del conflicto. Selecciona otra opción.')
            return
        }
        if (incertidumbreActual && (incertidumbreActual.estado !== 'sin-coincidencia' || !incertidumbreActual.reintentoConfirmado)) {
            setError('Consulta tus matrículas y confirma explícitamente el reintento de esta combinación antes de volver a enviarla.')
            return
        }
        envioEnCurso.current = true
        setEnviando(true)
        setError('')
        try {
            const consultaPrevioRegistro = await cargarMisMatriculas()
            if (consultaPrevioRegistro.error) {
                setError(`No se pudo comprobar si ya tienes una matrícula activa. No se envió la solicitud. ${consultaPrevioRegistro.error}`)
                return
            }
            if (matriculaActivaEncontrada(consultaPrevioRegistro.datos, seleccionActual)) {
                guardarBloqueo409(seleccionActual, 'duplicidad')
                setEnviosInciertos(actual => actual[claveSeleccionActual]
                    ? { ...actual, [claveSeleccionActual]: { ...actual[claveSeleccionActual], estado: 'encontrada', reintentoConfirmado: false } }
                    : actual)
                setPaso('seleccion')
                setError('Ya tienes una matrícula activa para este curso, grupo y período. Selecciona otra combinación.')
                return
            }
            const creada = await api.registrar({
                cursoId: Number(grupoSeleccionado.cursoId),
                grupoId: Number(grupoSeleccionado.grupoId)
            })
            setRegistroCreado(creada)
            if (incertidumbreActual) {
                setEnviosInciertos(actual => {
                    const siguiente = { ...actual }
                    delete siguiente[claveSeleccionActual]
                    return siguiente
                })
            }
            setEstadoVerificacion('loading')
            await verificarCreacion(creada)
        } catch (fallo) {
            const mensaje = mensajeError(fallo, 'consultar tus matrículas antes de decidir si vuelves a intentar.')
            if (fallo?.status === 0) {
                setEnviosInciertos(actual => ({ ...actual, [claveMatricula(seleccionActual)]: { ...seleccionActual, estado: 'pendiente', reintentoConfirmado: false } }))
                setError('La conexión se interrumpió y no sabemos si tu matrícula quedó registrada. Consulta tus matrículas antes de volver a intentarlo.')
            } else {
                if (fallo?.status === 409) {
                    const tipo = clasificarConflicto409(fallo)
                    guardarBloqueo409(seleccionActual, tipo)
                    setEnviosInciertos(actual => {
                        const siguiente = { ...actual }
                        delete siguiente[claveMatricula(seleccionActual)]
                        return siguiente
                    })
                    setPaso('seleccion')
                    setError(tipo === 'duplicidad'
                        ? 'Ya existe una matrícula activa para este curso, grupo y período.'
                        : tipo === 'cupo'
                            ? 'El grupo alcanzó su cupo máximo. Selecciona otro grupo.'
                            : 'No pudimos confirmar el motivo del conflicto. Esta combinación quedó bloqueada; selecciona otra opción.')
                    const consulta = await cargarMisMatriculas()
                    if (!consulta.error && matriculaActivaEncontrada(consulta.datos, seleccionActual)) {
                        guardarBloqueo409(seleccionActual, 'duplicidad')
                    }
                } else setError(mensaje)
            }
        } finally {
            envioEnCurso.current = false
            if (montado.current) setEnviando(false)
        }
    }

    async function consultarAntesDeReintentar() {
        if (!incertidumbreActual || !seleccionActual) return
        const clave = claveSeleccionActual
        const seleccionIncierta = { ...incertidumbreActual }
        setEnviosInciertos(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'loading', reintentoConfirmado: false } }))
        setError('')
        const consulta = await cargarMisMatriculas()
        if (consulta.error) {
            setEnviosInciertos(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'error', reintentoConfirmado: false } }))
            setError(`No se pudo comprobar el resultado. No repitas el POST todavía. ${consulta.error}`)
            return
        }
        if (matriculaActivaEncontrada(consulta.datos, seleccionIncierta)) {
            setEnviosInciertos(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'encontrada', reintentoConfirmado: false } }))
            guardarBloqueo409(seleccionIncierta, 'duplicidad')
            setError('Ya aparece una matrícula activa para ese curso y grupo. No se repetirá el POST para esta combinación.')
            return
        }
        setEnviosInciertos(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'sin-coincidencia', reintentoConfirmado: false } }))
        setPaso('confirmacion')
        setError('No aparece una matrícula activa para esta selección. El envío anterior podría tardar; confirma el reintento solo si deseas continuar.')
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
        setPaso('seleccion')
        setError('')
    }

    function cambiarSeleccionTrasConsulta() {
        setCursoId('')
        setGrupoId('')
        setPaso('seleccion')
        setError('')
    }

    return (
        <div className="mi-matricula">
            <section className="page-head">
                <div><h2>Mi matrícula</h2><p className="subtitle">Selecciona un curso y un grupo de un período activo para realizar tu matrícula.</p></div>
                {!registroCreado && <span className="mi-matricula-paso">{paso === 'seleccion' ? 'Selecciona curso y grupo' : 'Revisa y confirma'}</span>}
            </section>

            {opciones.estado === 'error' && <section className="panel" role="alert">
                <h3>No se pudieron cargar las opciones</h3><p>{opciones.error}</p>
                <button type="button" className="btn btn-soft" onClick={cargarOpciones}>Volver a intentar</button>
            </section>}
            {opciones.estado === 'loading' && <section className="panel" role="status" aria-busy="true">Cargando cursos y grupos disponibles…</section>}

            {opciones.estado === 'success' && !registroCreado && <>
                {paso === 'seleccion' ? <section className="panel mi-matricula-seleccion" aria-labelledby="mi-matricula-seleccion-titulo">
                    <div><h3 id="mi-matricula-seleccion-titulo">Selecciona curso y grupo</h3>
                        <p className="subtitle">Selecciona un curso para consultar los grupos disponibles.</p></div>
                    {!cursos.length ? <p className="empty" role="status">No hay cursos con grupos disponibles para matrícula.</p> : <>
                        <label className="field" htmlFor="mi-matricula-curso">Curso
                            <select id="mi-matricula-curso" value={cursoId} onChange={evento => elegirCurso(evento.target.value)}>
                                <option value="">Selecciona un curso</option>
                                {cursos.map(item => <option key={item.cursoId} value={id(item.cursoId)}>{item.cursoNombre}</option>)}
                            </select>
                        </label>
                        {cursoId && grupos.length === 0 && <p className="empty" role="status">Este curso no tiene grupos disponibles.</p>}
                        {Boolean(grupos.length) && <div className="mi-matricula-grupos" role="group" aria-label={`Grupos para ${cursoSeleccionado?.cursoNombre}`}>
                            {grupos.map(item => {
                                const seleccionado = grupoId === id(item.grupoId)
                                return <button type="button" key={item.grupoId} className={`mi-matricula-grupo${seleccionado ? ' seleccionado' : ''}`}
                                    aria-pressed={seleccionado} onClick={() => elegirGrupo(id(item.grupoId))}>
                                    <span className="mi-matricula-grupo-titulo">Grupo {item.numeroGrupo}</span>
                                    <span><strong>Profesor:</strong> {item.profesorNombre || 'No informado'}</span>
                                    <span><strong>Horario:</strong> {item.horario || 'No informado'}</span>
                                    <span><strong>Período:</strong> {periodo(item)}</span>
                                    <span><strong>Fechas:</strong> {fecha(item.fechaInicio)} al {fecha(item.fechaFin)}</span>
                                    {item.cupo !== null && item.cupo !== undefined && <span><strong>Capacidad máxima:</strong> {item.cupo}</span>}
                                </button>
                            })}
                        </div>}
                    </>}
                    {grupoSeleccionado && (matriculaActivaSeleccionada || cupoAgotadoSeleccionado || conflicto409Desconocido) && <p className="mi-matricula-error" role="alert">
                        {matriculaActivaSeleccionada ? 'Ya tienes una matrícula activa para este curso, grupo y período.'
                            : cupoAgotadoSeleccionado ? 'El grupo alcanzó su cupo máximo. Selecciona otro grupo.'
                                : 'Esta combinación quedó bloqueada por un conflicto que no se pudo identificar. Selecciona otra opción.'}
                    </p>}
                    {error && <p className="mi-matricula-error" role="alert">{error}</p>}
                    {incertidumbreActual && <div className="mi-matricula-aviso" role="alert">
                        <p>El resultado de una solicitud para esta combinación no está confirmado.</p>
                        <button type="button" className="btn btn-soft" disabled={incertidumbreActual.estado === 'loading'} onClick={consultarAntesDeReintentar}>
                            {incertidumbreActual.estado === 'loading' ? 'Consultando…' : 'Consultar mis matrículas'}
                        </button>
                        {incertidumbreActual.estado === 'encontrada' && <p>Ya existe una matrícula activa para esta combinación. El envío permanece bloqueado.</p>}
                        {incertidumbreActual.estado === 'error' && <p>No se pudo completar la consulta; esta combinación permanece bloqueada.</p>}
                        {incertidumbreActual.estado === 'sin-coincidencia' && <p>No aparece una matrícula activa. El envío anterior podría tardar; confirma el posible reintento antes de continuar.</p>}
                    </div>}
                    <div className="mi-matricula-acciones">
                        <button type="button" className="btn btn-primary" disabled={!cursoSeleccionado || !grupoSeleccionado || misMatriculas.estado === 'loading' || (incertidumbreActual && incertidumbreActual.estado !== 'sin-coincidencia') || matriculaActivaSeleccionada || cupoAgotadoSeleccionado || conflicto409Desconocido} onClick={revisarSeleccion}>
                            Revisar resumen
                        </button>
                    </div>
                </section> : <section className="panel" aria-labelledby="mi-matricula-confirmacion-titulo">
                    <h3 id="mi-matricula-confirmacion-titulo">Confirma tu matrícula</h3>
                    <p className="subtitle">Revisa tu selección antes de confirmar la matrícula.</p>
                    <dl className="mi-matricula-resumen">
                        <dt>Curso</dt><dd>{cursoSeleccionado?.cursoNombre}</dd>
                        <dt>Grupo</dt><dd>{grupoSeleccionado?.numeroGrupo}</dd>
                        <dt>Profesor</dt><dd>{grupoSeleccionado?.profesorNombre || 'No informado'}</dd>
                        <dt>Horario</dt><dd>{grupoSeleccionado?.horario || 'No informado'}</dd>
                        <dt>Período</dt><dd>{periodo(grupoSeleccionado)}</dd>
                        <dt>Fechas</dt><dd>{fecha(grupoSeleccionado?.fechaInicio)} al {fecha(grupoSeleccionado?.fechaFin)}</dd>
                        {grupoSeleccionado?.cupo !== null && grupoSeleccionado?.cupo !== undefined && <><dt>Capacidad máxima</dt><dd>{grupoSeleccionado.cupo}</dd></>}
                    </dl>
                    {error && <p className="mi-matricula-error" role="alert">{error}</p>}
                    {incertidumbreActual && <div className="mi-matricula-aviso" role="alert">
                        <p>El resultado del envío anterior para esta combinación sigue incierto.</p>
                        {incertidumbreActual.estado !== 'sin-coincidencia' ? <button type="button" className="btn btn-soft" disabled={incertidumbreActual.estado === 'loading'} onClick={consultarAntesDeReintentar}>
                            {incertidumbreActual.estado === 'loading' ? 'Consultando…' : 'Consultar mis matrículas antes de reintentar'}
                        </button> : <label>
                            <input type="checkbox" checked={Boolean(incertidumbreActual.reintentoConfirmado)} onChange={evento => setEnviosInciertos(actual => ({
                                ...actual,
                                [claveSeleccionActual]: { ...actual[claveSeleccionActual], reintentoConfirmado: evento.target.checked }
                            }))} />
                            Confirmo que deseo reintentar aunque la solicitud anterior todavía podría procesarse.
                        </label>}
                    </div>}
                    <form className="mi-matricula-acciones" onSubmit={confirmarMatricula}>
                        <button type="button" className="btn btn-soft" disabled={enviando} onClick={() => { setPaso('seleccion'); setError('') }}>Volver a la selección</button>
                        <button type="submit" className="btn btn-primary" disabled={enviando || misMatriculas.estado === 'loading' || Boolean(registroCreado) || matriculaActivaSeleccionada || cupoAgotadoSeleccionado || conflicto409Desconocido || Boolean(incertidumbreActual && (incertidumbreActual.estado !== 'sin-coincidencia' || !incertidumbreActual.reintentoConfirmado))}>
                            {enviando ? 'Registrando…' : incertidumbreActual ? 'Reintentar matrícula' : 'Confirmar matrícula'}
                        </button>
                    </form>
                </section>}
            </>}

            {registroCreado && <section className="panel mi-matricula-resultado" role="status" aria-live="polite">
                <h3>{estadoVerificacion === 'verified' ? 'Matrícula registrada' : 'Registro recibido'}</h3>
                <p>{registroCreado.id !== null && registroCreado.id !== undefined ? `Matrícula #${registroCreado.id}. ` : ''}
                    Estado: <strong>{registroCreado.estado || 'No informado'}</strong>.</p>
                {estadoVerificacion === 'loading' && <p>Actualizando tus matrículas…</p>}
                {estadoVerificacion === 'verified' && <p>La matrícula ya aparece en Mis matrículas.</p>}
                {estadoVerificacion === 'error' && <div className="mi-matricula-error" role="alert"><p>{errorVerificacion}</p>
                    <button type="button" className="btn btn-soft" disabled={misMatriculas.estado === 'loading'} onClick={actualizarConsulta}>Volver a consultar mis matrículas</button></div>}
                {estadoVerificacion === 'verified' && <button type="button" className="btn btn-primary" onClick={iniciarOtraMatricula}>Iniciar otra matrícula</button>}
            </section>}

            <section className="panel mi-matricula-listado" aria-labelledby="mi-matricula-listado-titulo">
                <div className="mi-matricula-listado-encabezado"><div><h3 id="mi-matricula-listado-titulo">Mis matrículas</h3>
                    <p className="subtitle">Aquí puedes consultar tus matrículas registradas.</p></div>
                    <button type="button" className="btn btn-soft" disabled={misMatriculas.estado === 'loading'} onClick={actualizarConsulta}>
                        {misMatriculas.estado === 'loading' ? 'Actualizando…' : 'Actualizar mis matrículas'}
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
