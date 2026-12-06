import { useCallback, useEffect, useMemo, useState } from 'react'
import { Modal } from '../../components/Modal'
import { usePaginacion } from '../../hooks/usePaginacion'
import { ControlesPaginacion } from '../../components/ControlesPaginacion'
import { ConfirmarEliminacion } from '../../components/ConfirmarEliminacion'
import { RowActionsMenu } from '../../components/RowActionsMenu'
import { prematriculasApi } from './prematriculas-api'
import './prematriculas.css'

const filtrosVacios = { periodoId: '', carreraId: '', cursoId: '', estudiante: '' }
const opcionesVacias = { periodos: [], carreras: [], cursos: [] }

function formularioVacio() {
    return {
        id: null,
        identificacionEstudiante: '',
        carreraId: '',
        cursos: [],
        observaciones: '',
        periodoId: ''
    }
}

export function Prematriculas({ cliente }) {
    const api = useMemo(() => prematriculasApi(cliente), [cliente])
    const [prematriculas, setPrematriculas] = useState([])
    const { visibles, pagina, total, setIndice, tamano } = usePaginacion(cliente, prematriculas)
    const [opciones, setOpciones] = useState(opcionesVacias)
    const [filtros, setFiltros] = useState(filtrosVacios)
    const [estado, setEstado] = useState('Cargando prematrículas…')
    const [error, setError] = useState('')
    const [aviso, setAviso] = useState('')
    const [formulario, setFormulario] = useState(null)
    const [detalle, setDetalle] = useState(null)
    const [pendiente, setPendiente] = useState(null)
    const [guardando, setGuardando] = useState(false)

    const cargar = useCallback(async (filtrosConsulta, idVisible) => {
        setEstado('Cargando prematrículas…')
        setError('')
        try {
            const datos = await api.listar(filtrosConsulta)
            if (!Array.isArray(datos)) throw new Error('No se pudo leer el listado de prematrículas.')
            setPrematriculas(datos)
            setIndice(Math.floor(Math.max(0, datos.findIndex(item => item.id === idVisible)) / tamano))
            setEstado(datos.length ? '' : 'No hay prematrículas para mostrar.')
            return true
        } catch (e) {
            setPrematriculas([])
            setEstado('')
            setError(e.message)
            return false
        }
    }, [api, setIndice, tamano])

    useEffect(() => {
        let vigente = true
        Promise.all([api.opciones(), api.listar(filtrosVacios)]).then(([datosOpciones, datos]) => {
            if (!vigente) return
            if (!Array.isArray(datos)) throw new Error('No se pudo leer el listado de prematrículas.')
            setOpciones({
                periodos: Array.isArray(datosOpciones?.periodos) ? datosOpciones.periodos : [],
                carreras: Array.isArray(datosOpciones?.carreras) ? datosOpciones.carreras : [],
                cursos: Array.isArray(datosOpciones?.cursos) ? datosOpciones.cursos : []
            })
            setPrematriculas(datos)
            setEstado(datos.length ? '' : 'No hay prematrículas para mostrar.')
        }).catch(e => {
            if (!vigente) return
            setEstado('')
            setError(e.message)
        })
        return () => { vigente = false }
    }, [api])

    const carreras = useMemo(() => new Map(opciones.carreras.map(item => [item.id, item.nombre])), [opciones.carreras])
    const cursos = useMemo(() => new Map(opciones.cursos.map(item => [item.id, item.nombre])), [opciones.cursos])
    const periodos = useMemo(() => new Map(opciones.periodos.map(item => [item.id, item.fechaInicio])), [opciones.periodos])
    const cursosFormulario = formulario?.carreraId ? cursosDeCarrera(formulario.carreraId) : []

    function cursosDeCarrera(carreraId) {
        return carreraId ? opciones.cursos.filter(curso => curso.carreraId === Number(carreraId)) : opciones.cursos
    }

    function cambiarFiltro(campo, valor) {
        setFiltros(actuales => ({ ...actuales, [campo]: valor }))
    }

    function cambiarCarreraFiltro(carreraId) {
        const disponibles = cursosDeCarrera(carreraId)
        setFiltros(actuales => ({
            ...actuales,
            carreraId,
            cursoId: disponibles.some(curso => curso.id === Number(actuales.cursoId)) ? actuales.cursoId : ''
        }))
    }

    function cambiarFormulario(campo, valor) {
        setFormulario(actual => ({ ...actual, [campo]: valor }))
    }

    function filtrar(evento) {
        evento.preventDefault()
        setAviso('')
        cargar(filtros)
    }

    function limpiar() {
        setFiltros(filtrosVacios)
        setAviso('')
        cargar(filtrosVacios)
    }

    function abrirNuevo() {
        setFormulario(formularioVacio())
        setError('')
        setAviso('')
    }

    async function abrirDetalle(id) {
        setError('')
        setAviso('')
        try {
            setDetalle(await api.obtener(id))
        } catch (e) {
            setError(e.message)
        }
    }

    async function abrirEdicion(id) {
        setError('')
        setAviso('')
        try {
            const item = await api.obtener(id)
            setFormulario({ ...item, observaciones: item.observaciones || '' })
        } catch (e) {
            setError(e.message)
        }
    }

    function seleccionarCurso(id, seleccionado) {
        setFormulario(actual => ({
            ...actual,
            cursos: seleccionado
                ? [...actual.cursos, id]
                : actual.cursos.filter(cursoId => cursoId !== id)
        }))
    }

    function seleccionarCarrera(valor) {
        const carreraId = Number(valor)
        setFormulario(actual => ({
            ...actual,
            carreraId: valor,
            cursos: actual.cursos.filter(id => opciones.cursos.some(curso => curso.id === id && curso.carreraId === carreraId))
        }))
    }

    async function guardar(evento) {
        evento.preventDefault()
        const identificacion = formulario.identificacionEstudiante.trim()
        if (!identificacion) return setError('La identificación del estudiante es obligatoria.')
        if (!formulario.carreraId) return setError('La carrera es obligatoria.')
        if (!formulario.cursos.length) return setError('Debe seleccionar al menos un curso.')
        if (!formulario.periodoId) return setError('El periodo es obligatorio.')

        const datos = {
            identificacionEstudiante: identificacion,
            carreraId: Number(formulario.carreraId),
            cursos: formulario.cursos,
            observaciones: formulario.observaciones.trim() || null,
            periodoId: Number(formulario.periodoId)
        }
        setGuardando(true)
        setError('')
        try {
            const editando = formulario.id !== null
            const guardada = editando ? await api.modificar(formulario.id, datos) : await api.crear(datos)
            setFormulario(null)
            if (!editando) setFiltros(filtrosVacios)
            if (await cargar(editando ? filtros : filtrosVacios, guardada.id)) {
                setAviso(editando ? 'Prematrícula modificada correctamente.' : 'Prematrícula creada correctamente.')
            }
        } catch (e) {
            setError(e.message)
        } finally {
            setGuardando(false)
        }
    }

    async function eliminar() {
        setGuardando(true)
        setError('')
        setAviso('')
        try {
            await api.eliminar(pendiente.id)
            setPendiente(null)
            if (await cargar(filtros)) setAviso('Prematrícula eliminada correctamente.')
        } catch (e) {
            setPendiente(null)
            setError(e.message)
        } finally {
            setGuardando(false)
        }
    }

    return <div className="prematriculas">
        {pendiente && <ConfirmarEliminacion
            titulo="Eliminar prematrícula"
            mensaje={`¿Confirma eliminar la prematrícula ${pendiente.id}? Esta operación no se puede deshacer.`}
            onCancelar={() => setPendiente(null)} onConfirmar={eliminar} ocupado={guardando} />}

        <div className="page-head">
            <div><h1>Prematrículas</h1><p className="subtitle">Prematrículas de periodos futuros</p></div>
            <button type="button" className="btn btn-primary" onClick={abrirNuevo}>Nueva prematrícula</button>
        </div>

        <section className="panel" aria-label="Listado de prematrículas">
            <form className="prematriculas-filtros" onSubmit={filtrar}>
                <div className="field"><label htmlFor="filtro-prematricula-periodo">Periodo</label>
                    <select id="filtro-prematricula-periodo" value={filtros.periodoId}
                        onChange={e => cambiarFiltro('periodoId', e.target.value)}>
                        <option value="">Todos los periodos futuros</option>
                        {opciones.periodos.map(item => <option key={item.id} value={item.id}>
                            {item.id} - {item.fechaInicio}
                        </option>)}
                    </select></div>
                <div className="field"><label htmlFor="filtro-prematricula-carrera">Carrera</label>
                    <select id="filtro-prematricula-carrera" value={filtros.carreraId}
                        onChange={e => cambiarCarreraFiltro(e.target.value)}>
                        <option value="">Todas las carreras</option>
                        {opciones.carreras.map(item => <option key={item.id} value={item.id}>{item.nombre}</option>)}
                    </select></div>
                <div className="field"><label htmlFor="filtro-prematricula-curso">Curso</label>
                    <select id="filtro-prematricula-curso" value={filtros.cursoId}
                        onChange={e => cambiarFiltro('cursoId', e.target.value)}>
                        <option value="">Todos los cursos</option>
                        {cursosDeCarrera(filtros.carreraId).map(item => <option key={item.id} value={item.id}>{item.nombre}</option>)}</select></div>
                <div className="field"><label htmlFor="filtro-prematricula-estudiante">Estudiante</label>
                    <input id="filtro-prematricula-estudiante" value={filtros.estudiante}
                        placeholder="Identificación" onChange={e => cambiarFiltro('estudiante', e.target.value)} /></div>
                <button type="submit" className="btn btn-primary">Filtrar</button>
                <button type="button" className="btn btn-soft" onClick={limpiar}>Limpiar</button>
            </form>

            {error && !formulario && <p role="alert" className="aviso error">{error}</p>}
            {aviso && <p role="status" className="aviso">{aviso}</p>}
            {estado && <p role="status">{estado}</p>}
            {!estado && <div className="prematriculas-tabla"><table>
                <thead><tr><th>ID</th><th>Estudiante</th><th>Carrera</th><th>Cursos</th><th>Periodo</th><th>Observaciones</th><th>Acciones</th></tr></thead>
                <tbody>{visibles.map(item => <tr key={item.id}>
                    <td>{item.id}</td>
                    <td>{item.identificacionEstudiante}</td>
                    <td>{carreras.get(item.carreraId) || item.carreraId}</td>
                    <td>{item.cursos.map(id => cursos.get(id) || id).join(', ')}</td>
                    <td>{periodos.has(item.periodoId) ? `${item.periodoId} - ${periodos.get(item.periodoId)}` : item.periodoId}</td>
                    <td>{item.observaciones || 'Sin observaciones'}</td>
                    <td><RowActionsMenu rowLabel={`prematrícula ${item.id}`} actions={[
                        { label: 'Detalle', onSelect: () => abrirDetalle(item.id) },
                        { label: 'Editar', onSelect: () => abrirEdicion(item.id) },
                        { label: 'Eliminar', danger: true, onSelect: () => setPendiente(item) }
                    ]} /></td>
                </tr>)}</tbody>
            </table></div>}
            {!estado && <ControlesPaginacion pagina={pagina} total={total} setIndice={setIndice} />}
        </section>

        {detalle && <Modal titulo="Detalle de prematrícula" onCerrar={() => setDetalle(null)}>
            <dl className="prematriculas-detalle">
                <div><dt>ID</dt><dd>{detalle.id}</dd></div>
                <div><dt>Estudiante</dt><dd>{detalle.identificacionEstudiante}</dd></div>
                <div><dt>Carrera</dt><dd>{carreras.get(detalle.carreraId) || detalle.carreraId}</dd></div>
                <div><dt>Cursos</dt><dd>{detalle.cursos.map(id => cursos.get(id) || id).join(', ')}</dd></div>
                <div><dt>Periodo</dt><dd>{periodos.has(detalle.periodoId) ? `${detalle.periodoId} - ${periodos.get(detalle.periodoId)}` : detalle.periodoId}</dd></div>
                <div><dt>Observaciones</dt><dd>{detalle.observaciones || 'Sin observaciones'}</dd></div>
            </dl>
        </Modal>}

        {formulario && <Modal titulo={formulario.id === null ? 'Nueva prematrícula' : 'Editar prematrícula'}
            ocupado={guardando} onCerrar={() => { setFormulario(null); setError('') }}>
            {error && <p role="alert" className="aviso error">{error}</p>}
            <form className="prematriculas-formulario" onSubmit={guardar}>
                <div className="field"><label htmlFor="prematricula-estudiante">Identificación del estudiante</label>
                    <input id="prematricula-estudiante" value={formulario.identificacionEstudiante}
                        maxLength={30} required onChange={e => cambiarFormulario('identificacionEstudiante', e.target.value)} /></div>
                <div className="field"><label htmlFor="prematricula-carrera">Carrera</label>
                    <select id="prematricula-carrera" value={formulario.carreraId} required onChange={e => seleccionarCarrera(e.target.value)}>
                        <option value="">Seleccione una carrera</option>
                        {opciones.carreras.map(item => <option key={item.id} value={item.id}>{item.nombre}</option>)}</select></div>
                <fieldset className="prematriculas-cursos">
                    <legend>Cursos</legend>
                    {!formulario.carreraId && <p>Seleccione una carrera para ver sus cursos.</p>}
                    {formulario.carreraId && !cursosFormulario.length && <p>No hay cursos disponibles para la carrera.</p>}
                    {cursosFormulario.map(item => <label key={item.id}>
                        <input type="checkbox" checked={formulario.cursos.includes(item.id)}
                            onChange={e => seleccionarCurso(item.id, e.target.checked)} />
                        <span>{item.nombre}</span>
                    </label>)}
                </fieldset>
                <div className="field"><label htmlFor="prematricula-periodo">Periodo</label>
                    <select id="prematricula-periodo" value={formulario.periodoId} required
                        onChange={e => cambiarFormulario('periodoId', e.target.value)}>
                        <option value="">Seleccione un periodo futuro</option>
                        {opciones.periodos.map(item => <option key={item.id} value={item.id}>{item.id} - {item.fechaInicio}</option>)}</select></div>
                <div className="field"><label htmlFor="prematricula-observaciones">Observaciones (opcional)</label>
                    <textarea id="prematricula-observaciones" value={formulario.observaciones}
                        onChange={e => cambiarFormulario('observaciones', e.target.value)} /></div>
                <div className="prematriculas-acciones">
                    <button type="submit" className="btn btn-primary" disabled={guardando}>Guardar</button>
                    <button type="button" className="btn btn-soft" disabled={guardando}
                        onClick={() => { setFormulario(null); setError('') }}>Cancelar</button>
                </div>
            </form>
        </Modal>}
    </div>
}
