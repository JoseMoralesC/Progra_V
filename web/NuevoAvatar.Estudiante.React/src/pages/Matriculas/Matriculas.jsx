import { useCallback, useEffect, useMemo, useRef, useState } from 'react'
import { matriculasApi } from './matriculas-api'
import '../Instituciones/instituciones.css'
import './matriculas.css'

const catalogosIniciales = {
    estudiantes: { datos: [], estado: 'loading', error: '' },
    cursos: { datos: [], estado: 'loading', error: '' },
    periodos: { datos: [], estado: 'loading', error: '' },
    grupos: { datos: [], estado: 'loading', error: '' }
}

const catalogos = [
    { clave: 'estudiantes', titulo: 'Expedientes de estudiantes', api: 'estudiantes' },
    { clave: 'cursos', titulo: 'Cursos', api: 'cursos' },
    { clave: 'periodos', titulo: 'Períodos', api: 'periodos' },
    { clave: 'grupos', titulo: 'Grupos', api: 'grupos' }
]

const pasos = ['Estudiante', 'Curso', 'Grupo', 'Confirmación']
const id = valor => String(valor ?? '')
const listadoInicial = { filas: [], estado: 'idle', error: '', filtros: null }

function normalizarBusqueda(valor) {
    return String(valor ?? '').normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLocaleLowerCase('es').trim()
}

function clasificarConflicto409(error) {
    const texto = normalizarBusqueda(error?.message || error?.mensaje || '')
    if (/(duplicad|matriculas? activas?|matriculas? existentes?|ya existe|ya esta matriculad)/.test(texto)) return 'duplicidad'
    if (texto.includes('cupo') || texto.includes('capacidad')) return 'cupo'
    return 'desconocido'
}

function mensajeBloqueo409(tipo) {
    if (tipo === 'duplicidad') return 'Este estudiante ya tiene una matrícula activa para el curso, grupo y período seleccionados.'
    if (tipo === 'cupo') return 'El grupo alcanzó su capacidad máxima. Puedes elegir otro grupo.'
    return 'No se pudo confirmar el motivo del conflicto. Esta combinación quedó bloqueada; elige otra.'
}

function claveSeleccion(seleccion) {
    return [seleccion?.identificacion, seleccion?.cursoId, seleccion?.grupoId, seleccion?.periodoId].map(id).join('|')
}

function filaActivaDeSeleccion(filas, seleccion) {
    return filas.some(fila => id(fila.identificacionEstudiante) === id(seleccion.identificacion)
        && id(fila.cursoId) === id(seleccion.cursoId)
        && id(fila.grupoId) === id(seleccion.grupoId)
        && id(fila.periodoId) === id(seleccion.periodoId)
        && String(fila.estado || '').trim().toLocaleUpperCase('es') === 'ACTIVA')
}

function fechaCorta(valor) {
    return valor ? String(valor).slice(0, 10) : '—'
}

function hoyLocal() {
    const hoy = new Date()
    const mes = String(hoy.getMonth() + 1).padStart(2, '0')
    const dia = String(hoy.getDate()).padStart(2, '0')
    return `${hoy.getFullYear()}-${mes}-${dia}`
}

function evaluarPeriodo(periodo, hoy) {
    const inicio = fechaCorta(periodo?.fechaInicio)
    const fin = fechaCorta(periodo?.fechaFin)
    const fechasValidas = /^\d{4}-\d{2}-\d{2}$/.test(inicio) && /^\d{4}-\d{2}-\d{2}$/.test(fin)
    const declarado = String(periodo?.estado || '').trim().toLocaleUpperCase('es')
    const estadoPorFechas = !fechasValidas ? null
        : hoy < inicio ? 'FUTURO' : hoy > fin ? 'CERRADO' : 'ACTIVO'
    return {
        activo: estadoPorFechas === 'ACTIVO' && declarado === 'ACTIVO',
        inconsistente: estadoPorFechas === null ? declarado === 'ACTIVO' : declarado !== estadoPorFechas
    }
}

function textoSeguroCsv(valor) {
    const texto = String(valor ?? '')
    const seguro = /^[\s\u0000-\u001f]*[=+@-]/.test(texto) ? `'${texto}` : texto
    return `"${seguro.replace(/"/g, '""')}"`
}

function exportarCsv(filas, cursoId, grupoId) {
    const encabezados = ['Matrícula', 'Identificación', 'Estudiante', 'Curso', 'Grupo', 'Período', 'Estado de matrícula', 'Fecha de matrícula', 'Cupo informado']
    const contenido = [encabezados, ...filas.map(fila => [
        fila.id, fila.identificacionEstudiante, fila.nombreEstudiante, fila.nombreCurso,
        fila.numeroGrupo, fila.periodo, fila.estado, fila.fechaMatricula, fila.cupo
    ])].map(fila => fila.map(textoSeguroCsv).join(',')).join('\r\n')
    const archivo = new Blob([`\uFEFF${contenido}`], { type: 'text/csv;charset=utf-8' })
    const url = URL.createObjectURL(archivo)
    const enlace = document.createElement('a')
    enlace.href = url
    enlace.download = `matriculas_curso_${cursoId}_grupo_${grupoId}.csv`
    document.body.appendChild(enlace)
    enlace.click()
    enlace.remove()
    URL.revokeObjectURL(url)
}

function CatalogoEstado({ item, estado, onReintentar }) {
    const total = estado.estado === 'success' ? estado.datos.length : null
    return <div className={`matriculas-catalogo-estado ${estado.estado}`}>
        <div><strong>{item.titulo}</strong><span>{estado.estado === 'loading' ? 'Consultando…'
            : estado.estado === 'error' ? 'No disponible'
                : total === 0 ? 'Sin datos' : `${total} disponibles`}</span></div>
        {estado.estado === 'error' && <div className="matriculas-catalogo-error" role="alert">
            <span>{estado.error}</span>
            <button type="button" className="btn btn-soft" onClick={onReintentar}>Reintentar</button>
        </div>}
    </div>
}

function PasoActual({ children }) {
    return <section className="panel matriculas-paso-panel">{children}</section>
}

export function Matriculas({ cliente }) {
    const api = useMemo(() => matriculasApi(cliente), [cliente])
    const [datosCatalogos, setDatosCatalogos] = useState(catalogosIniciales)
    const [paso, setPaso] = useState(1)
    const [estudiante, setEstudiante] = useState(null)
    const [curso, setCurso] = useState(null)
    const [grupo, setGrupo] = useState(null)
    const [busquedaEstudiante, setBusquedaEstudiante] = useState('')
    const [busquedaCurso, setBusquedaCurso] = useState('')
    const [error, setError] = useState('')
    const [guardando, setGuardando] = useState(false)
    const [resultado, setResultado] = useState(null)
    const [solicitudesInciertas, setSolicitudesInciertas] = useState({})
    const [bloqueos409, setBloqueos409] = useState({})
    const [filtroCursoId, setFiltroCursoId] = useState('')
    const [filtroGrupoId, setFiltroGrupoId] = useState('')
    const [pestana, setPestana] = useState('registrar')
    const [busquedaListado, setBusquedaListado] = useState('')
    const [busquedaCursoConsulta, setBusquedaCursoConsulta] = useState('')
    const [selectorCursoAbierto, setSelectorCursoAbierto] = useState(false)
    const [listado, setListado] = useState(listadoInicial)
    const mounted = useRef(false)
    const envioEnCurso = useRef(false)
    const secuenciaListado = useRef(0)
    const secuencias = useRef({ estudiantes: 0, cursos: 0, periodos: 0, grupos: 0 })

    const cargarCatalogo = useCallback(async clave => {
        const definicion = catalogos.find(item => item.clave === clave)
        if (!definicion) return
        const secuencia = ++secuencias.current[clave]
        setDatosCatalogos(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'loading', error: '' } }))

        try {
            const datos = await api[definicion.api]()
            if (!Array.isArray(datos)) throw new Error(`No pudimos cargar ${definicion.titulo.toLocaleLowerCase('es')}. Inténtalo de nuevo.`)
            if (!mounted.current || secuencia !== secuencias.current[clave]) return
            setDatosCatalogos(actual => ({ ...actual, [clave]: { datos, estado: 'success', error: '' } }))
        } catch (fallo) {
            if (!mounted.current || secuencia !== secuencias.current[clave]) return
            setDatosCatalogos(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'error', error: fallo.message } }))
        }
    }, [api])

    useEffect(() => {
        mounted.current = true
        catalogos.forEach(({ clave }) => { cargarCatalogo(clave) })
        return () => { mounted.current = false }
    }, [cargarCatalogo])

    const consultarMatriculas = useCallback(async (cursoId, grupoId) => {
        if (!cursoId || !grupoId) return
        setBusquedaListado('')
        const secuencia = ++secuenciaListado.current
        const filtros = { cursoId: String(cursoId), grupoId: String(grupoId) }
        setListado(actual => ({ ...actual, estado: 'loading', error: '', filtros }))
        try {
            const respuesta = await api.listar(cursoId, grupoId)
            if (!Array.isArray(respuesta)) throw new Error('No pudimos mostrar las matrículas de esta selección.')
            if (!mounted.current || secuencia !== secuenciaListado.current) return
            setListado({ filas: respuesta, estado: 'success', error: '', filtros })
        } catch (fallo) {
            if (!mounted.current || secuencia !== secuenciaListado.current) return
            setListado({ filas: [], estado: 'error', error: fallo.message, filtros })
        }
    }, [api])

    useEffect(() => {
        secuenciaListado.current += 1
        setListado(listadoInicial)
        setFiltroGrupoId('')
        setBusquedaListado('')
    }, [filtroCursoId])

    useEffect(() => {
        secuenciaListado.current += 1
        setListado(listadoInicial)
        setBusquedaListado('')
    }, [filtroGrupoId])

    const estudiantes = datosCatalogos.estudiantes.datos
    const cursos = datosCatalogos.cursos.datos
    const periodos = datosCatalogos.periodos.datos
    const grupos = datosCatalogos.grupos.datos
    const fechaActual = hoyLocal()
    const periodosInconsistentes = periodos.filter(periodo => evaluarPeriodo(periodo, fechaActual).inconsistente)

    const estudiantesFiltrados = estudiantes.filter(item => {
        const texto = busquedaEstudiante.trim().toLocaleLowerCase('es')
        return !texto || [item.nombreCompleto, item.identificacion]
            .some(valor => String(valor || '').toLocaleLowerCase('es').includes(texto))
    })
    const cursosFiltrados = cursos.filter(item => String(item.nombre || '').toLocaleLowerCase('es')
        .includes(busquedaCurso.trim().toLocaleLowerCase('es')))
    const periodosPorId = new Map(periodos.map(item => [id(item.periodoId), item]))
    const gruposPorId = new Map(grupos.map(item => [id(item.grupoId), item]))
    const estudiantesPorIdentificacion = new Map(estudiantes.map(item => [id(item.identificacion), item]))
    const cursosPorId = new Map(cursos.map(item => [id(item.cursoId), item]))
    const gruposParaFiltro = grupos.filter(item => !filtroCursoId || id(item.cursoId) === filtroCursoId)
    const cursosConsultaFiltrados = cursos.filter(item => normalizarBusqueda(item.nombre).includes(normalizarBusqueda(busquedaCursoConsulta)))
    const listadoCoincideConFiltros = listado.filtros?.cursoId === filtroCursoId && listado.filtros?.grupoId === filtroGrupoId
    const filasListadoCompletas = listadoCoincideConFiltros ? listado.filas.map(item => {
        const grupoRelacionado = gruposPorId.get(id(item.grupoId))
        const periodoRelacionado = periodosPorId.get(id(item.periodoId))
        return {
            ...item,
            nombreEstudiante: estudiantesPorIdentificacion.get(id(item.identificacionEstudiante))?.nombreCompleto || 'No disponible en el catálogo',
            nombreCurso: cursosPorId.get(id(item.cursoId))?.nombre || 'No disponible en el catálogo',
            numeroGrupo: grupoRelacionado?.numeroGrupo ?? item.grupoId,
            cupo: grupoRelacionado?.cupo ?? '',
            periodo: periodoRelacionado ? `${periodoRelacionado.anio}/${periodoRelacionado.numeroPeriodo}` : item.periodoId
        }
    }) : []
    const filasListado = filasListadoCompletas.filter(item => {
        const texto = normalizarBusqueda(busquedaListado).replace(/^#\s*/, '')
        if (!texto) return true
        return id(item.id).includes(texto.replace(/^#/, ''))
            || normalizarBusqueda(item.nombreEstudiante).includes(texto)
    })
    const gruposElegibles = grupos.filter(item => {
        if (!curso || id(item.cursoId) !== id(curso.cursoId)) return false
        const periodo = periodosPorId.get(id(item.periodoId))
        return Boolean(periodo && evaluarPeriodo(periodo, fechaActual).activo)
    })
    function validarGrupoSeleccionadoAhora() {
        const grupoActual = grupos.find(item => id(item.grupoId) === id(grupo?.grupoId))
        const periodoActual = periodos.find(item => id(item.periodoId) === id(grupoActual?.periodoId))
        return Boolean(grupoActual && curso && id(grupoActual.cursoId) === id(curso.cursoId) &&
            periodoActual && evaluarPeriodo(periodoActual, hoyLocal()).activo)
    }

    function elegirEstudiante(seleccionado) {
        if (id(estudiante?.identificacion) === id(seleccionado.identificacion)) {
            setEstudiante(null)
            setCurso(null)
            setGrupo(null)
            setPaso(1)
        } else {
            setCurso(null)
            setGrupo(null)
            setEstudiante(seleccionado)
        }
        setResultado(null)
        setError('')
    }

    function elegirCurso(seleccionado) {
        if (id(curso?.cursoId) === id(seleccionado.cursoId)) {
            setCurso(null)
            setGrupo(null)
            setPaso(2)
        } else {
            setCurso(seleccionado)
            setGrupo(null)
        }
        setResultado(null)
        setError('')
    }

    function elegirGrupo(seleccionado) {
        setGrupo(actual => id(actual?.grupoId) === id(seleccionado.grupoId) ? null : seleccionado)
        setResultado(null)
        setError('')
    }

    function avanzar() {
        setError('')
        if (paso === 1) {
            if (!estudiante || !estudiantes.some(item => id(item.identificacion) === id(estudiante.identificacion))) {
                setError('Selecciona un estudiante con expediente disponible.')
                return
            }
        }
        if (paso === 2) {
            if (!curso || !cursos.some(item => id(item.cursoId) === id(curso.cursoId))) {
                setError('Selecciona un curso disponible.')
                return
            }
        }
        if (paso === 3 && !validarGrupoSeleccionadoAhora()) {
                setError('Selecciona un grupo de un período activo.')
            return
        }
        setPaso(actual => Math.min(4, actual + 1))
    }

    function retroceder() {
        if (guardando) return
        setError('')
        setPaso(actual => Math.max(1, actual - 1))
    }

    function cambiarPasoAnterior(destino) {
        if (guardando || destino >= paso) return
        setError('')
        setPaso(destino)
    }

    async function confirmarMatricula() {
        if (envioEnCurso.current || guardando || resultado) return
        setError('')
        if (!estudiante) { setPaso(1); setError('Selecciona un estudiante antes de confirmar.'); return }
        if (!curso) { setPaso(2); setError('Selecciona un curso antes de confirmar.'); return }
        if (!validarGrupoSeleccionadoAhora()) { setPaso(3); setError('El grupo seleccionado ya no corresponde a un período activo. Selecciona otro grupo.'); return }
        if (matriculaDuplicadaActual || bloqueo409Actual) {
            if (matriculaDuplicadaActual && bloqueo409Actual !== 'duplicidad') {
                setBloqueos409(actual => ({ ...actual, [claveActual]: 'duplicidad' }))
            }
            setError(matriculaDuplicadaActual ? mensajeBloqueo409('duplicidad') : mensajeBloqueo409(bloqueo409Actual))
            return
        }
        if (incertidumbreActual && (incertidumbreActual.estado !== 'sin-coincidencia' || !incertidumbreActual.reintentoConfirmado)) {
            setError('Consulta el listado antes de intentarlo de nuevo. Solo podrás reintentar si no aparece una matrícula activa.')
            return
        }

        envioEnCurso.current = true
        setGuardando(true)
        try {
            let matriculasPrevias
            try {
                matriculasPrevias = await api.listar(seleccionActual.cursoId, seleccionActual.grupoId)
            } catch (fallo) {
                setError('No pudimos comprobar si ya existe una matrícula para esta selección. No se envió la solicitud.')
                return
            }
            if (!Array.isArray(matriculasPrevias)) {
                setError('No pudimos comprobar las matrículas de este grupo. No se envió la solicitud.')
                return
            }
            if (filaActivaDeSeleccion(matriculasPrevias, seleccionActual)) {
                setBloqueos409(actual => ({ ...actual, [claveSeleccion(seleccionActual)]: 'duplicidad' }))
                setError('Ya existe una matrícula activa para este estudiante, curso, grupo y período. Selecciona otra combinación.')
                return
            }
            const confirmacion = await api.registrar({
                identificacionEstudiante: estudiante.identificacion,
                cursoId: Number(curso.cursoId),
                grupoId: Number(grupo.grupoId),
                periodoId: Number(grupo.periodoId)
            })
            setResultado(confirmacion || {})
            if (incertidumbreActual) {
                setSolicitudesInciertas(actual => {
                    const siguiente = { ...actual }
                    delete siguiente[claveActual]
                    return siguiente
                })
            }
            setError('')
            if (filtroCursoId === id(curso.cursoId) && filtroGrupoId === id(grupo.grupoId)) {
                void consultarMatriculas(filtroCursoId, filtroGrupoId)
            }
        } catch (fallo) {
            if (fallo.status === 409) {
                const tipo = clasificarConflicto409(fallo)
                const seleccion = { ...seleccionActual }
                setBloqueos409(actual => ({ ...actual, [claveSeleccion(seleccion)]: tipo }))
                setSolicitudesInciertas(actual => {
                    const siguiente = { ...actual }
                    delete siguiente[claveSeleccion(seleccion)]
                    return siguiente
                })
                setError(mensajeBloqueo409(tipo))
                try {
                    const filas = await api.listar(seleccion.cursoId, seleccion.grupoId)
                    if (Array.isArray(filas) && filaActivaDeSeleccion(filas, seleccion)) {
                        setBloqueos409(actual => ({ ...actual, [claveSeleccion(seleccion)]: 'duplicidad' }))
                    }
                } catch (_) {
                    // El 409 queda bloqueado por combinación; no se infiere otra causa si el listado falla.
                }
            } else if (fallo.status === 0) {
                setSolicitudesInciertas(actual => ({ ...actual, [claveSeleccion(seleccionActual)]: { ...seleccionActual, estado: 'pendiente', reintentoConfirmado: false } }))
                setError('No sabemos si la matrícula se registró. Consulta el listado del grupo antes de intentarlo de nuevo.')
            } else if (fallo.status === 401) {
                setError('Tu sesión venció. Inicia sesión de nuevo para continuar.')
            } else if (fallo.status === 403) {
                setError('No tienes permiso para realizar esta operación.')
            } else if (fallo.status === 422) {
                setError(`No se pudo registrar la matrícula con los datos seleccionados. ${fallo.message}`)
            } else {
                setError(`No fue posible registrar la matrícula. ${fallo.message}`)
            }
        } finally {
            envioEnCurso.current = false
            setGuardando(false)
        }
    }

    function iniciarNuevaMatricula() {
        if (guardando) return
        setPaso(1)
        setEstudiante(null)
        setCurso(null)
        setGrupo(null)
        setBusquedaEstudiante('')
        setError('')
        setResultado(null)
    }

    const periodosPorGrupo = grupo ? periodosPorId.get(id(grupo.periodoId)) : null
    const cupoDisponible = grupo?.cupo !== null && grupo?.cupo !== undefined && grupo?.cupo !== '' && Number.isFinite(Number(grupo?.cupo))
    const seleccionActual = estudiante && curso && grupo ? {
        identificacion: estudiante.identificacion,
        cursoId: curso.cursoId,
        grupoId: grupo.grupoId,
        periodoId: grupo.periodoId
    } : null
    const claveActual = seleccionActual ? claveSeleccion(seleccionActual) : ''
    const bloqueo409Actual = bloqueos409[claveActual]
    const matriculaDuplicadaActual = Boolean(seleccionActual && (
        bloqueo409Actual === 'duplicidad' ||
        (listadoCoincideConFiltros && filaActivaDeSeleccion(listado.filas, seleccionActual))
    ))
    const incertidumbreActual = claveActual ? solicitudesInciertas[claveActual] : null
    const solicitudInciertaActual = Boolean(incertidumbreActual)

    useEffect(() => {
        if (!matriculaDuplicadaActual || !claveActual || bloqueo409Actual === 'duplicidad') return
        setBloqueos409(actual => actual[claveActual] === 'duplicidad'
            ? actual : { ...actual, [claveActual]: 'duplicidad' })
    }, [bloqueo409Actual, claveActual, matriculaDuplicadaActual])

    async function consultarResultadoIncierto() {
        if (!incertidumbreActual || incertidumbreActual.estado === 'loading') return
        const clave = claveActual
        const solicitud = { ...incertidumbreActual }
        setSolicitudesInciertas(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'loading', reintentoConfirmado: false } }))
        setError('')
        try {
            const filas = await api.listar(solicitud.cursoId, solicitud.grupoId)
            if (!Array.isArray(filas)) throw new Error('No pudimos mostrar las matrículas de esta selección.')
            if (filaActivaDeSeleccion(filas, solicitud)) {
                setSolicitudesInciertas(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'encontrada', reintentoConfirmado: false } }))
                setBloqueos409(actual => ({ ...actual, [clave]: 'duplicidad' }))
                setError('La matrícula activa ya aparece en el listado. No se repetirá el registro.')
                return
            }
            setSolicitudesInciertas(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'sin-coincidencia', reintentoConfirmado: false } }))
            setError('No aparece una matrícula activa para esta selección. La solicitud anterior aún podría estar en proceso; confirma el reintento solo si deseas continuar.')
        } catch (fallo) {
            setSolicitudesInciertas(actual => ({ ...actual, [clave]: { ...actual[clave], estado: 'error', reintentoConfirmado: false } }))
            setError(`No se pudo verificar el resultado anterior. El reintento sigue bloqueado. ${fallo?.message || ''}`.trim())
        }
    }

    return <div className="matriculas-page">
        <div className="page-head">
            <div>
                <p className="crumb">Administración / Académico</p>
                <h1>Matrículas</h1>
                <p className="subtitle">Registra a un estudiante en un grupo de un período activo.</p>
            </div>
        </div>

        <div className="matriculas-pestanas" role="tablist" aria-label="Secciones de matrículas">
            <button type="button" role="tab" aria-selected={pestana === 'registrar'} className={pestana === 'registrar' ? 'activa' : ''}
                onClick={() => setPestana('registrar')}>Registrar matrícula</button>
            <button type="button" role="tab" aria-selected={pestana === 'consultar'} className={pestana === 'consultar' ? 'activa' : ''}
                onClick={() => setPestana('consultar')}>Consultar matrículas</button>
        </div>

        {pestana === 'registrar' && <>
        <section className="panel matriculas-flujo" aria-label="Pasos de matrícula">
            <ol className="matriculas-pasos">
                {pasos.map((nombre, indice) => {
                    const numero = indice + 1
                    const completado = numero < paso
                    return <li key={nombre} className={`${paso === numero ? 'actual' : ''} ${completado ? 'completado' : ''}`}>
                        <button type="button" className="matriculas-paso-boton" aria-current={paso === numero ? 'step' : undefined}
                            disabled={guardando || numero >= paso} onClick={() => cambiarPasoAnterior(numero)}>
                            <span className="matriculas-paso-numero">{completado ? '✓' : numero}</span>
                            <span>{nombre}</span>
                        </button>
                    </li>
                })}
            </ol>
        </section>

        <section className="matriculas-catalogo-estados" aria-label="Estado de los catálogos">
            {catalogos.map(item => <CatalogoEstado key={item.clave} item={item} estado={datosCatalogos[item.clave]}
                onReintentar={() => cargarCatalogo(item.clave)} />)}
        </section>

        {periodosInconsistentes.length > 0 && <p className="aviso error" role="status">
            Algunos períodos tienen fechas que no coinciden con su estado y no están disponibles para matrícula.
        </p>}
        {error && <p className="aviso error matriculas-error" role="alert">{error}</p>}

        {resultado ? <section className="panel matriculas-resultado" role="status">
            <span className="matriculas-resultado-icono" aria-hidden="true">✓</span>
            <div><h2>Matrícula registrada</h2>
                <p>La matrícula{resultado.id ? ` #${resultado.id}` : ''} se registró para {estudiante?.nombreCompleto}.</p>
                <p>{curso?.nombre} · Grupo {grupo?.numeroGrupo} · Período {periodosPorGrupo?.anio} / {periodosPorGrupo?.numeroPeriodo}</p>
                <button type="button" className="btn btn-primary" onClick={iniciarNuevaMatricula}>Iniciar otra matrícula</button>
            </div>
        </section> : <>
            {paso === 1 && <PasoActual>
                <div className="matriculas-paso-encabezado"><div><span className="eyebrow">PASO 1 DE 4</span><h2>Seleccionar estudiante</h2>
                    <p className="subtitle">Busca por nombre o identificación. El catálogo corresponde a expedientes de estudiantes.</p></div>
                    {estudiante && <span className="status">Seleccionado</span>}
                </div>
                {datosCatalogos.estudiantes.estado === 'loading' ? <p role="status">Cargando expedientes…</p>
                    : datosCatalogos.estudiantes.estado === 'error' ? <p role="alert" className="aviso error">No se puede seleccionar un estudiante hasta recuperar el catálogo. {datosCatalogos.estudiantes.error}</p>
                        : estudiantes.length === 0 ? <p role="status" className="empty">No hay expedientes de estudiantes disponibles.</p> : <>
                            <label className="field matriculas-busqueda" htmlFor="matriculas-buscar-estudiante">Buscar estudiante
                                <input id="matriculas-buscar-estudiante" type="search" value={busquedaEstudiante} disabled={guardando}
                                    onChange={evento => setBusquedaEstudiante(evento.target.value)} placeholder="Nombre o identificación" />
                            </label>
                            <ul className="matriculas-opciones" aria-label="Estudiantes encontrados">
                                {estudiantesFiltrados.map(item => <li key={item.identificacion}>
                                    <button type="button" className={`matriculas-opcion ${id(estudiante?.identificacion) === id(item.identificacion) ? 'seleccionada' : ''}`}
                                        aria-pressed={id(estudiante?.identificacion) === id(item.identificacion)} aria-label={`${id(estudiante?.identificacion) === id(item.identificacion) ? 'Quitar selección de' : 'Seleccionar'} ${item.nombreCompleto}`} disabled={guardando}
                                        onClick={() => elegirEstudiante(item)}>
                                        <span><strong>{item.nombreCompleto}</strong><small>Identificación: {item.identificacion}</small>
                                            {id(estudiante?.identificacion) === id(item.identificacion) && <small>Clic para quitar la selección</small>}</span>
                                        <span className="matriculas-opcion-marca" aria-hidden="true">{id(estudiante?.identificacion) === id(item.identificacion) ? '✓' : '+'}</span>
                                    </button>
                                </li>)}
                            </ul>
                            {estudiantesFiltrados.length === 0 && <p className="empty" role="status">No hay estudiantes que coincidan con la búsqueda.</p>}
                        </>}
                <div className="instituciones-acciones"><button type="button" className="btn btn-primary" disabled={guardando || !estudiante} onClick={avanzar}>Continuar al curso</button></div>
            </PasoActual>}

            {paso === 2 && <PasoActual>
                <div className="matriculas-paso-encabezado"><div><span className="eyebrow">PASO 2 DE 4</span><h2>Seleccionar curso</h2>
                    <p className="subtitle">Estudiante: {estudiante?.nombreCompleto} · Identificación: {estudiante?.identificacion}</p></div>
                    <button type="button" className="btn btn-soft" disabled={guardando} onClick={() => cambiarPasoAnterior(1)}>Cambiar estudiante</button>
                </div>
                {datosCatalogos.cursos.estado === 'loading' ? <p role="status">Cargando cursos…</p>
                    : datosCatalogos.cursos.estado === 'error' ? <p role="alert" className="aviso error">No se puede seleccionar un curso hasta recuperar el catálogo. {datosCatalogos.cursos.error}</p>
                        : cursos.length === 0 ? <p role="status" className="empty">No hay cursos disponibles.</p> : <>
                            <label className="field matriculas-busqueda" htmlFor="matriculas-buscar-curso">Buscar curso
                                <input id="matriculas-buscar-curso" type="search" value={busquedaCurso} disabled={guardando}
                                    onChange={evento => setBusquedaCurso(evento.target.value)} placeholder="Nombre del curso" />
                            </label>
                            <ul className="matriculas-opciones" aria-label="Cursos encontrados">
                                {cursosFiltrados.map(item => <li key={item.cursoId}>
                                    <button type="button" className={`matriculas-opcion ${id(curso?.cursoId) === id(item.cursoId) ? 'seleccionada' : ''}`}
                                        aria-pressed={id(curso?.cursoId) === id(item.cursoId)} aria-label={`${id(curso?.cursoId) === id(item.cursoId) ? 'Quitar selección de' : 'Seleccionar'} ${item.nombre}`} disabled={guardando}
                                        onClick={() => elegirCurso(item)}>
                                        <span><strong>{item.nombre}</strong><small>Carrera {item.carreraId} · Nivel {item.nivel}</small>
                                            {id(curso?.cursoId) === id(item.cursoId) && <small>Clic para quitar la selección</small>}</span>
                                        <span className="matriculas-opcion-marca" aria-hidden="true">{id(curso?.cursoId) === id(item.cursoId) ? '✓' : '+'}</span>
                                    </button>
                                </li>)}
                            </ul>
                            {cursosFiltrados.length === 0 && <p className="empty" role="status">No hay cursos que coincidan con la búsqueda.</p>}
                        </>}
                <div className="instituciones-acciones"><button type="button" className="btn btn-soft" disabled={guardando} onClick={retroceder}>Volver</button>
                    <button type="button" className="btn btn-primary" disabled={guardando || !curso} onClick={avanzar}>Continuar a grupos</button></div>
            </PasoActual>}

            {paso === 3 && <PasoActual>
                <div className="matriculas-paso-encabezado"><div><span className="eyebrow">PASO 3 DE 4</span><h2>Seleccionar grupo</h2>
                    <p className="subtitle">Curso: {curso?.nombre} · Estudiante: {estudiante?.nombreCompleto}</p></div>
                    <button type="button" className="btn btn-soft" disabled={guardando} onClick={() => cambiarPasoAnterior(2)}>Cambiar curso</button>
                </div>
                {datosCatalogos.grupos.estado === 'loading' || datosCatalogos.periodos.estado === 'loading'
                    ? <p role="status">Cargando grupos y períodos…</p>
                    : datosCatalogos.grupos.estado === 'error' || datosCatalogos.periodos.estado === 'error'
                        ? <p role="alert" className="aviso error">Se necesitan los catálogos de grupos y períodos para continuar. Revisa el estado de cada catálogo arriba.</p>
                        : gruposElegibles.length === 0 ? <p role="status" className="empty">Este curso no tiene grupos disponibles en períodos activos.</p> : <ul className="matriculas-opciones" aria-label="Grupos de períodos activos">
                            {gruposElegibles.map(item => {
                                const periodo = periodosPorId.get(id(item.periodoId))
                                const seleccionado = id(grupo?.grupoId) === id(item.grupoId)
                                const tieneCupo = item.cupo !== null && item.cupo !== undefined && item.cupo !== '' && Number.isFinite(Number(item.cupo))
                                return <li key={item.grupoId}>
                                    <button type="button" className={`matriculas-opcion ${seleccionado ? 'seleccionada' : ''}`} aria-pressed={seleccionado} disabled={guardando}
                                        aria-label={`${seleccionado ? 'Quitar selección del' : 'Seleccionar el'} grupo ${item.numeroGrupo}`}
                                        onClick={() => elegirGrupo(item)}>
                                        <span><strong>Grupo {item.numeroGrupo}</strong>
                                            {seleccionado && <small>Clic para quitar la selección</small>}
                                            <small>Período {periodo.anio} · {periodo.numeroPeriodo} · {fechaCorta(periodo.fechaInicio)} al {fechaCorta(periodo.fechaFin)}</small>
                                            <small>Estado del período: {periodo.estado}</small>
                                            {tieneCupo && <small>Capacidad máxima: {item.cupo}</small>}
                                        </span><span className="matriculas-opcion-marca" aria-hidden="true">{seleccionado ? '✓' : '+'}</span>
                                    </button>
                                </li>
                            })}
                        </ul>}
                <p className="matriculas-nota">El cupo indica la capacidad máxima del grupo; no confirma espacios disponibles.</p>
                <div className="instituciones-acciones"><button type="button" className="btn btn-soft" disabled={guardando} onClick={retroceder}>Volver</button>
                    <button type="button" className="btn btn-primary" disabled={guardando || !grupo} onClick={avanzar}>Revisar matrícula</button></div>
            </PasoActual>}

            {paso === 4 && <PasoActual>
                <div className="matriculas-paso-encabezado"><div><span className="eyebrow">PASO 4 DE 4</span><h2>Confirmar matrícula</h2>
                    <p className="subtitle">Revisa la información antes de confirmar.</p></div></div>
                <dl className="matriculas-resumen">
                    <dt>Estudiante</dt><dd>{estudiante?.nombreCompleto}</dd>
                    <dt>Identificación</dt><dd>{estudiante?.identificacion}</dd>
                    <dt>Curso</dt><dd>{curso?.nombre}</dd>
                    <dt>Grupo</dt><dd>{grupo?.numeroGrupo}</dd>
                    <dt>Período</dt><dd>{periodosPorGrupo?.anio} · {periodosPorGrupo?.numeroPeriodo} · {periodosPorGrupo?.estado} ({fechaCorta(periodosPorGrupo?.fechaInicio)} al {fechaCorta(periodosPorGrupo?.fechaFin)})</dd>
                    {cupoDisponible && <><dt>Capacidad máxima</dt><dd>{grupo.cupo}</dd></>}
                </dl>
                {matriculaDuplicadaActual && <p className="aviso error" role="alert">{mensajeBloqueo409('duplicidad')} Elige otra combinación.</p>}
                {solicitudInciertaActual && <div className="matriculas-verificacion" role="alert">
                    <p>El resultado del envío anterior no está confirmado. Consulta las matrículas de este estudiante, curso y grupo antes de reintentar.</p>
                    <button type="button" className="btn btn-soft" disabled={guardando || incertidumbreActual.estado === 'loading'} onClick={consultarResultadoIncierto}>
                        {incertidumbreActual.estado === 'loading' ? 'Consultando…' : 'Consultar resultado anterior'}
                    </button>
                    {incertidumbreActual.estado === 'sin-coincidencia' && <>
                        <p>La consulta terminó sin una matrícula activa coincidente. La solicitud anterior todavía podría estar procesándose.</p>
                        <label><input type="checkbox" checked={Boolean(incertidumbreActual.reintentoConfirmado)} onChange={evento => setSolicitudesInciertas(actual => ({
                            ...actual,
                            [claveActual]: { ...actual[claveActual], reintentoConfirmado: evento.target.checked }
                        }))} disabled={guardando} />
                            Confirmo que deseo realizar un reintento manual pese a que el resultado anterior podría completarse después.</label>
                    </>}
                    {incertidumbreActual.estado === 'encontrada' && <p>La matrícula activa ya aparece en el listado. No se habilitará otro envío para esta combinación.</p>}
                    {incertidumbreActual.estado === 'error' && <p>La consulta falló; el reintento permanece bloqueado.</p>}
                </div>}
                <div className="instituciones-acciones"><button type="button" className="btn btn-soft" disabled={guardando} onClick={retroceder}>Volver al grupo</button>
                    <button type="button" className="btn btn-primary" disabled={guardando || Boolean(bloqueo409Actual) || matriculaDuplicadaActual || (incertidumbreActual && (incertidumbreActual.estado !== 'sin-coincidencia' || !incertidumbreActual.reintentoConfirmado))} onClick={confirmarMatricula}>
                        {guardando ? 'Registrando matrícula…' : solicitudInciertaActual ? 'Reintentar matrícula' : 'Confirmar matrícula'}
                    </button></div>
            </PasoActual>}
        </>}
        </>}

        {pestana === 'consultar' && <section className="panel matriculas-listado" aria-labelledby="matriculas-listado-titulo">
            <div className="matriculas-listado-encabezado">
                <div><p className="eyebrow">CONSULTA ADMINISTRATIVA</p><h2 id="matriculas-listado-titulo">Listado de matriculados</h2>
                    <p className="subtitle">Consulta las matrículas registradas por curso y grupo.</p></div>
                <div className="instituciones-acciones">
                    <button type="button" className="btn btn-soft" disabled={!filtroCursoId || !filtroGrupoId || listado.estado === 'loading'}
                        onClick={() => consultarMatriculas(filtroCursoId, filtroGrupoId)}>
                        {listado.estado === 'loading' ? 'Consultando…' : listado.estado === 'success' ? 'Actualizar listado' : 'Consultar matrículas'}
                    </button>
                    <button type="button" className="btn btn-primary" disabled={listado.estado !== 'success' || filasListadoCompletas.length === 0}
                        onClick={() => exportarCsv(filasListadoCompletas, filtroCursoId, filtroGrupoId)}>Exportar CSV</button>
                </div>
            </div>

            <div className="matriculas-filtros">
                <div className="field">
                    <label htmlFor="matriculas-filtro-curso">Curso</label>
                    <div className="matriculas-curso-combobox">
                        <input id="matriculas-filtro-curso" type="search" role="combobox" aria-autocomplete="list" aria-expanded={selectorCursoAbierto}
                            aria-controls="matriculas-opciones-curso" value={busquedaCursoConsulta} placeholder="Escribe para buscar un curso"
                            disabled={datosCatalogos.cursos.estado !== 'success'} onFocus={() => setSelectorCursoAbierto(true)}
                            onChange={evento => {
                                setBusquedaCursoConsulta(evento.target.value)
                                setFiltroCursoId('')
                                setSelectorCursoAbierto(true)
                            }} />
                        {selectorCursoAbierto && <ul id="matriculas-opciones-curso" className="matriculas-curso-opciones" role="listbox">
                            {cursosConsultaFiltrados.map(item => <li key={item.cursoId} role="option" aria-selected={id(item.cursoId) === filtroCursoId}>
                                <button type="button" onClick={() => {
                                    setFiltroCursoId(id(item.cursoId))
                                    setBusquedaCursoConsulta(item.nombre)
                                    setSelectorCursoAbierto(false)
                                }}>{item.nombre}</button>
                            </li>)}
                            {cursosConsultaFiltrados.length === 0 && <li className="empty">No hay cursos coincidentes.</li>}
                        </ul>}
                    </div>
                </div>
                <label className="field" htmlFor="matriculas-filtro-grupo">Grupo · período
                    <select id="matriculas-filtro-grupo" value={filtroGrupoId}
                        disabled={!filtroCursoId || datosCatalogos.grupos.estado !== 'success'}
                        onChange={evento => setFiltroGrupoId(evento.target.value)}>
                        <option value="">Seleccione un grupo</option>
                        {gruposParaFiltro.map(item => {
                            const periodo = periodosPorId.get(id(item.periodoId))
                            return <option key={item.grupoId} value={id(item.grupoId)}>
                                Grupo {item.numeroGrupo} · {periodo ? `${periodo.anio}/${periodo.numeroPeriodo}` : `Período ${item.periodoId}`}
                            </option>
                        })}
                    </select>
                </label>
            </div>

            {!filtroCursoId || !filtroGrupoId ? <p className="empty" role="status">Selecciona un curso y un grupo antes de consultar.</p>
                : listado.estado === 'loading' ? <p role="status">Consultando matrículas…</p>
                    : listado.estado === 'error' ? <div className="aviso error" role="alert"><p>No fue posible consultar las matrículas. {listado.error}</p>
                        <button type="button" className="btn btn-soft" onClick={() => consultarMatriculas(filtroCursoId, filtroGrupoId)}>Reintentar consulta</button></div>
                        : listado.estado === 'success' && filasListadoCompletas.length === 0 ? <p className="empty" role="status">No hay matrículas activas para este curso y grupo.</p>
                            : listado.estado === 'success' && <>
                                <label className="field matriculas-busqueda-listado" htmlFor="matriculas-buscar-resultados">Buscar matrículas
                                    <input id="matriculas-buscar-resultados" type="search" value={busquedaListado} onChange={evento => setBusquedaListado(evento.target.value)} placeholder="Número o nombre del estudiante" />
                                </label>
                                {filasListado.length === 0 ? <p className="empty" role="status">No se encontraron matrículas con ese criterio.</p> : <>
                                <p className="matriculas-listado-resumen" role="status">{filasListado.length} de {filasListadoCompletas.length} matrículas activas.</p>
                                <div className="matriculas-listado-filas" aria-label="Matrículas activas consultadas">
                                    {filasListado.map(item => {
                                        const grupoRelacionado = gruposPorId.get(id(item.grupoId))
                                        const periodoRelacionado = periodosPorId.get(id(item.periodoId))
                                        return <article className="matriculas-fila" key={item.id}>
                                            <div className="matriculas-fila-titulo"><h3>{item.nombreEstudiante}</h3><span>Matrícula #{item.id}</span></div>
                                            <dl>
                                                <dt>Identificación</dt><dd>{item.identificacionEstudiante}</dd>
                                                <dt>Curso</dt><dd>{item.nombreCurso}</dd>
                                                <dt>Grupo</dt><dd>{item.numeroGrupo}</dd>
                                                <dt>Período</dt><dd>{item.periodo}{periodoRelacionado?.estado ? ` · Estado del período: ${periodoRelacionado.estado}` : ''}</dd>
                                                <dt>Estado de matrícula</dt><dd>{item.estado}</dd>
                                                <dt>Fecha de matrícula</dt><dd>{item.fechaMatricula || '—'}</dd>
                                                {grupoRelacionado?.cupo !== null && grupoRelacionado?.cupo !== undefined && <><dt>Cupo informado</dt><dd>{grupoRelacionado.cupo}</dd></>}
                                            </dl>
                                        </article>
                                    })}
                                </div>
                                </>}
                            </>}
        </section>}
    </div>
}
