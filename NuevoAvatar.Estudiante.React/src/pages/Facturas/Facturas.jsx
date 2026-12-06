import { useCallback, useEffect, useMemo, useState } from 'react'
import { Modal } from '../../components/Modal'
import { usePaginacion } from '../../hooks/usePaginacion'
import { ControlesPaginacion } from '../../components/ControlesPaginacion'
import { RowActionsMenu } from '../../components/RowActionsMenu'
import { facturasApi } from './facturas-api'
import './facturas.css'

const filtrosVacios = { periodoId: '', estudiante: '', estado: '' }
const moneda = new Intl.NumberFormat('es-CR', {
    style: 'currency',
    currency: 'CRC',
    minimumFractionDigits: 2
})
const fecha = new Intl.DateTimeFormat('es-CR', { dateStyle: 'short', timeStyle: 'short' })

function formatearFecha(valor) {
    const momento = new Date(valor)
    return Number.isNaN(momento.getTime()) ? valor : fecha.format(momento)
}

function DetalleFactura({ factura, onAnular }) {
    return <div className="factura-documento">
        <div className="factura-encabezado">
            <div><h2>Factura #{factura.id}</h2><p>Servicios estudiantiles</p></div>
            <dl>
                <div><dt>Estudiante</dt><dd>{factura.identificacionEstudiante}</dd></div>
                <div><dt>Matrícula</dt><dd>{factura.matriculaId}</dd></div>
                <div><dt>Periodo</dt><dd>{factura.periodoId}</dd></div>
                <div><dt>Estado</dt><dd>{factura.estado}</dd></div>
                <div><dt>Fecha</dt><dd>{formatearFecha(factura.fechaFactura)}</dd></div>
                {factura.motivoAnulacion && <div><dt>Motivo de anulación</dt><dd>{factura.motivoAnulacion}</dd></div>}
            </dl>
        </div>
        <div className="factura-detalle"><table>
            <thead><tr><th>Detalle</th><th>Monto</th></tr></thead>
            <tbody>{factura.detalles.map(item => <tr key={item.id}>
                <td>{item.descripcion}</td><td>{moneda.format(item.monto)}</td>
            </tr>)}</tbody>
        </table></div>
        <dl className="factura-totales">
            <div><dt>Subtotal</dt><dd>{moneda.format(factura.subtotal)}</dd></div>
            <div><dt>Impuesto (2%)</dt><dd>{moneda.format(factura.impuesto)}</dd></div>
            <div><dt>Total</dt><dd>{moneda.format(factura.total)}</dd></div>
        </dl>
        {factura.estado === 'PENDIENTE' && <div className="factura-documento-acciones">
            <button type="button" className="btn btn-danger" onClick={onAnular}>Anular factura</button>
        </div>}
    </div>
}

export function Facturas({ cliente }) {
    const api = useMemo(() => facturasApi(cliente), [cliente])
    const [opciones, setOpciones] = useState([])
    const [facturas, setFacturas] = useState([])
    const { visibles, pagina, total, setIndice, tamano } = usePaginacion(cliente, facturas)
    const [filtros, setFiltros] = useState(filtrosVacios)
    const [estudiante, setEstudiante] = useState('')
    const [matriculaId, setMatriculaId] = useState('')
    const [formularioAbierto, setFormularioAbierto] = useState(false)
    const [detalle, setDetalle] = useState(null)
    const [facturaAnular, setFacturaAnular] = useState(null)
    const [motivoAnulacion, setMotivoAnulacion] = useState('')
    const [estadoLista, setEstadoLista] = useState('Cargando facturas…')
    const [error, setError] = useState('')
    const [aviso, setAviso] = useState('')
    const [guardando, setGuardando] = useState(false)
    const [anulando, setAnulando] = useState(false)

    const cargarFacturas = useCallback(async (filtrosConsulta, idVisible) => {
        setEstadoLista('Cargando facturas…')
        setError('')
        try {
            const datos = await api.listar(filtrosConsulta)
            if (!Array.isArray(datos)) throw new Error('No se pudo leer el listado de facturas.')
            setFacturas(datos)
            setIndice(Math.floor(Math.max(0, datos.findIndex(item => item.id === idVisible)) / tamano))
            setEstadoLista(datos.length ? '' : 'No hay facturas para mostrar.')
            return true
        } catch (e) {
            setFacturas([])
            setEstadoLista('')
            setError(e.message)
            return false
        }
    }, [api, setIndice, tamano])

    useEffect(() => {
        let vigente = true
        Promise.all([api.opciones(), api.listar(filtrosVacios)]).then(([datosOpciones, datosFacturas]) => {
            if (!vigente) return
            if (!Array.isArray(datosOpciones) || !Array.isArray(datosFacturas)) {
                throw new Error('No se pudo cargar la administración de facturas.')
            }
            setOpciones(datosOpciones)
            setFacturas(datosFacturas)
            setEstadoLista(datosFacturas.length ? '' : 'No hay facturas para mostrar.')
        }).catch(e => {
            if (!vigente) return
            setEstadoLista('')
            setError(e.message)
        })
        return () => { vigente = false }
    }, [api])

    const estudiantes = useMemo(() => [...new Set(opciones.map(item => item.identificacionEstudiante))]
        .sort((a, b) => a.localeCompare(b, 'es')), [opciones])
    const matriculas = opciones.filter(item => item.identificacionEstudiante === estudiante)

    function cambiarFiltro(campo, valor) {
        setFiltros(actuales => ({ ...actuales, [campo]: valor }))
    }

    function filtrar(evento) {
        evento.preventDefault()
        setAviso('')
        cargarFacturas(filtros)
    }

    function limpiar() {
        setFiltros(filtrosVacios)
        setAviso('')
        cargarFacturas(filtrosVacios)
    }

    function abrirFormulario() {
        setEstudiante('')
        setMatriculaId('')
        setError('')
        setAviso('')
        setFormularioAbierto(true)
    }

    function cambiarEstudiante(valor) {
        setEstudiante(valor)
        setMatriculaId('')
    }

    async function crear(evento) {
        evento.preventDefault()
        const id = Number(matriculaId)
        if (!Number.isInteger(id) || id <= 0) return setError('Debe seleccionar una matrícula.')
        setGuardando(true)
        setError('')
        try {
            const creada = await api.crear(id)
            setOpciones(actuales => actuales.filter(item => item.matriculaId !== id))
            setFormularioAbierto(false)
            setFiltros(filtrosVacios)
            await cargarFacturas(filtrosVacios, creada.id)
            setDetalle(creada)
            setAviso('Factura creada correctamente.')
        } catch (e) {
            setError(e.message)
        } finally {
            setGuardando(false)
        }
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

    function abrirAnulacion(factura) {
        setMotivoAnulacion('')
        setError('')
        setAviso('')
        setFacturaAnular(factura)
    }

    async function anular(evento) {
        evento.preventDefault()
        const motivo = motivoAnulacion.trim()
        if (!motivo) return setError('El motivo de anulación es obligatorio.')
        setAnulando(true)
        setError('')
        try {
            const anulada = await api.reversar(facturaAnular.id, motivo)
            setFacturaAnular(null)
            setDetalle(anulada)
            setAviso('Factura anulada correctamente.')
            await cargarFacturas(filtros)
            try {
                const disponibles = await api.opciones()
                if (Array.isArray(disponibles)) setOpciones(disponibles)
            } catch {
                setError('La factura fue anulada, pero no se pudieron actualizar las matrículas disponibles.')
            }
        } catch (e) {
            setError(e.message)
        } finally {
            setAnulando(false)
        }
    }

    return <div className="facturas">
        <div className="page-head">
            <div><h1>Facturas</h1><p className="subtitle">Administración de facturas ligadas a matrícula</p></div>
            <button type="button" className="btn btn-primary" onClick={abrirFormulario}
                disabled={!opciones.length}>Nueva factura</button>
        </div>

        <section className="panel" aria-label="Listado de facturas">
            <form className="facturas-filtros" onSubmit={filtrar}>
                <div className="field"><label htmlFor="factura-filtro-periodo">Periodo</label>
                    <input id="factura-filtro-periodo" type="number" min="1" value={filtros.periodoId}
                        onChange={e => cambiarFiltro('periodoId', e.target.value)} /></div>
                <div className="field"><label htmlFor="factura-filtro-estudiante">Estudiante</label>
                    <input id="factura-filtro-estudiante" value={filtros.estudiante} placeholder="Identificación"
                        onChange={e => cambiarFiltro('estudiante', e.target.value)} /></div>
                <div className="field"><label htmlFor="factura-filtro-estado">Estado</label>
                    <select id="factura-filtro-estado" value={filtros.estado}
                        onChange={e => cambiarFiltro('estado', e.target.value)}>
                        <option value="">Todos los estados</option>
                        <option value="PENDIENTE">Pendiente</option>
                        <option value="PAGADA">Pagada</option>
                        <option value="ANULADA">Anulada</option>
                    </select></div>
                <button type="submit" className="btn btn-primary">Filtrar</button>
                <button type="button" className="btn btn-soft" onClick={limpiar}>Limpiar</button>
            </form>

            {error && !formularioAbierto && !facturaAnular && !detalle && <p role="alert" className="aviso error">{error}</p>}
            {aviso && <p role="status" className="aviso">{aviso}</p>}
            {estadoLista && <p role="status">{estadoLista}</p>}
            {!estadoLista && <div className="facturas-tabla"><table>
                <thead><tr><th>ID</th><th>Estudiante</th><th>Periodo</th><th>Total</th><th>Estado</th><th>Fecha</th><th>Acciones</th></tr></thead>
                <tbody>{visibles.map(item => <tr key={item.id}>
                    <td>{item.id}</td>
                    <td>{item.identificacionEstudiante}</td>
                    <td>{item.periodoId}</td>
                    <td>{moneda.format(item.total)}</td>
                    <td>{item.estado}</td>
                    <td>{formatearFecha(item.fechaFactura)}</td>
                    <td><RowActionsMenu rowLabel={`factura ${item.id}`} actions={[
                        { label: 'Detalle', onSelect: () => abrirDetalle(item.id) },
                        item.estado === 'PENDIENTE' && { label: 'Anular', danger: true, onSelect: () => abrirAnulacion(item) }
                    ]} /></td>
                </tr>)}</tbody>
            </table></div>}
            {!estadoLista && <ControlesPaginacion pagina={pagina} total={total} setIndice={setIndice} />}
        </section>

        {formularioAbierto && <Modal titulo="Nueva factura" ocupado={guardando}
            onCerrar={() => { setFormularioAbierto(false); setError('') }}>
            {error && <p role="alert" className="aviso error">{error}</p>}
            <form className="factura-formulario" onSubmit={crear}>
                <div className="field"><label htmlFor="factura-estudiante">Estudiante</label>
                    <select id="factura-estudiante" value={estudiante} required
                        onChange={e => cambiarEstudiante(e.target.value)}>
                        <option value="">Seleccione un estudiante</option>
                        {estudiantes.map(identificacion => <option key={identificacion} value={identificacion}>
                            {identificacion}
                        </option>)}
                    </select></div>
                <div className="field"><label htmlFor="factura-matricula">Matrícula</label>
                    <select id="factura-matricula" value={matriculaId} required disabled={!estudiante}
                        onChange={e => setMatriculaId(e.target.value)}>
                        <option value="">Seleccione una matrícula</option>
                        {matriculas.map(item => <option key={item.matriculaId} value={item.matriculaId}>
                            #{item.matriculaId} - Curso {item.cursoId} - Grupo {item.grupoId} - Periodo {item.periodoId}
                        </option>)}
                    </select></div>
                <div className="factura-formulario-acciones">
                    <button type="submit" className="btn btn-primary" disabled={guardando}>Crear factura</button>
                    <button type="button" className="btn btn-soft" disabled={guardando}
                        onClick={() => { setFormularioAbierto(false); setError('') }}>Cancelar</button>
                </div>
            </form>
        </Modal>}

        {detalle && <Modal titulo="Detalle de factura" onCerrar={() => setDetalle(null)}>
            <DetalleFactura factura={detalle} onAnular={() => {
                const seleccionada = detalle
                setDetalle(null)
                abrirAnulacion(seleccionada)
            }} />
        </Modal>}

        {facturaAnular && <Modal titulo="Anular factura" ocupado={anulando}
            onCerrar={() => { setFacturaAnular(null); setError('') }}>
            {error && <p role="alert" className="aviso error">{error}</p>}
            <form className="factura-anulacion" onSubmit={anular}>
                <p>¿Confirma la anulación de la factura #{facturaAnular.id}?</p>
                <div className="field"><label htmlFor="factura-motivo-anulacion">Motivo</label>
                    <textarea id="factura-motivo-anulacion" value={motivoAnulacion} required maxLength={500}
                        onChange={e => setMotivoAnulacion(e.target.value)} /></div>
                <div className="factura-formulario-acciones">
                    <button type="submit" className="btn btn-danger" disabled={anulando}>Confirmar anulación</button>
                    <button type="button" className="btn btn-soft" disabled={anulando}
                        onClick={() => { setFacturaAnular(null); setError('') }}>Cancelar</button>
                </div>
            </form>
        </Modal>}
    </div>
}
