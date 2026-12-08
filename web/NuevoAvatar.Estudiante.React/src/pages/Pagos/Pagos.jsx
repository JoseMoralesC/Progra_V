import { useEffect, useMemo, useState } from 'react'
import { Modal } from '../../components/Modal'
import { usePaginacion } from '../../hooks/usePaginacion'
import { ControlesPaginacion } from '../../components/ControlesPaginacion'
import { RowActionsMenu } from '../../components/RowActionsMenu'
import { pagosApi } from './pagos-api'
import './pagos.css'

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

function DetallePago({ pago, onReversar }) {
    return <div className="pago-documento">
        <dl className="pago-detalle">
            <div><dt>Pago</dt><dd>#{pago.id}</dd></div>
            <div><dt>Factura</dt><dd>#{pago.facturaId}</dd></div>
            <div><dt>Periodo</dt><dd>{pago.periodoId}</dd></div>
            <div><dt>Monto</dt><dd>{moneda.format(pago.monto)}</dd></div>
            <div><dt>Estado</dt><dd>{pago.estado}</dd></div>
            <div><dt>Fecha</dt><dd>{formatearFecha(pago.fechaPago)}</dd></div>
            {pago.motivoReversion && <div><dt>Motivo del reverso</dt><dd>{pago.motivoReversion}</dd></div>}
        </dl>
        {pago.estado === 'APLICADO' && <div className="pago-documento-acciones">
            <button type="button" className="btn btn-danger" onClick={onReversar}>Reversar pago</button>
        </div>}
    </div>
}

function ComprobantePago({ pago }) {
    return <article className="pago-comprobante">
        <header><h2>Nuevo Avatar</h2><p>Comprobante de pago</p></header>
        <dl>
            <div><dt>Número de pago</dt><dd>#{pago.id}</dd></div>
            <div><dt>Factura cancelada</dt><dd>#{pago.facturaId}</dd></div>
            <div><dt>Periodo</dt><dd>{pago.periodoId}</dd></div>
            <div><dt>Fecha</dt><dd>{formatearFecha(pago.fechaPago)}</dd></div>
            <div><dt>Monto pagado</dt><dd>{moneda.format(pago.monto)}</dd></div>
            <div><dt>Estado</dt><dd>{pago.estado}</dd></div>
        </dl>
    </article>
}

export function Pagos({ cliente }) {
    const api = useMemo(() => pagosApi(cliente), [cliente])
    const [opciones, setOpciones] = useState([])
    const [pagos, setPagos] = useState([])
    const { visibles, pagina, total, setIndice, tamano } = usePaginacion(cliente, pagos)
    const [periodoId, setPeriodoId] = useState('')
    const [facturaId, setFacturaId] = useState('')
    const [formularioAbierto, setFormularioAbierto] = useState(false)
    const [pagoRegistrado, setPagoRegistrado] = useState(null)
    const [comprobante, setComprobante] = useState(null)
    const [pagoReversar, setPagoReversar] = useState(null)
    const [motivoReversion, setMotivoReversion] = useState('')
    const [cargando, setCargando] = useState(true)
    const [estadoLista, setEstadoLista] = useState('Indique un periodo para consultar los pagos.')
    const [guardando, setGuardando] = useState(false)
    const [reversando, setReversando] = useState(false)
    const [error, setError] = useState('')
    const [aviso, setAviso] = useState('')

    useEffect(() => {
        let vigente = true
        api.opciones().then(datos => {
            if (!vigente) return
            if (!Array.isArray(datos)) throw new Error('No se pudieron consultar las facturas pendientes.')
            setOpciones(datos)
        }).catch(e => {
            if (vigente) setError(e.message)
        }).finally(() => {
            if (vigente) setCargando(false)
        })
        return () => { vigente = false }
    }, [api])

    const factura = opciones.find(item => item.facturaId === Number(facturaId))

    async function cargarPagos(periodo, idVisible) {
        const id = Number(periodo)
        if (!Number.isInteger(id) || id <= 0) {
            setPagos([])
            setEstadoLista('Indique un periodo válido para consultar los pagos.')
            return false
        }
        setEstadoLista('Consultando pagos…')
        setError('')
        try {
            const datos = await api.listar(id)
            if (!Array.isArray(datos)) throw new Error('No se pudo leer el listado de pagos.')
            setPagos(datos)
            setIndice(Math.floor(Math.max(0, datos.findIndex(item => item.id === idVisible)) / tamano))
            setEstadoLista(datos.length ? '' : 'No hay pagos registrados en este periodo.')
            return true
        } catch (e) {
            setPagos([])
            setEstadoLista('No se pudieron consultar los pagos.')
            setError(e.message)
            return false
        }
    }

    function consultar(evento) {
        evento.preventDefault()
        setAviso('')
        cargarPagos(periodoId)
    }

    function abrirFormulario() {
        setFacturaId('')
        setError('')
        setAviso('')
        setFormularioAbierto(true)
    }

    async function registrar(evento) {
        evento.preventDefault()
        if (!factura || factura.estado !== 'PENDIENTE') {
            return setError('Debe seleccionar una factura pendiente.')
        }
        const monto = Number(factura.total)
        if (!Number.isFinite(monto) || monto <= 0) {
            return setError('La factura no tiene un monto válido.')
        }
        setGuardando(true)
        setError('')
        try {
            const creado = await api.crear(factura.facturaId, monto)
            setOpciones(actuales => actuales.filter(item => item.facturaId !== factura.facturaId))
            setFormularioAbierto(false)
            setPagoRegistrado(creado)
            setAviso('Pago registrado correctamente.')
            setPeriodoId(String(creado.periodoId))
            await cargarPagos(creado.periodoId, creado.id)
        } catch (e) {
            setError(e.message)
        } finally {
            setGuardando(false)
        }
    }

    function abrirReversion(pago) {
        setPagoRegistrado(null)
        setPagoReversar(pago)
        setMotivoReversion('')
        setError('')
        setAviso('')
    }

    async function abrirDetalle(id) {
        setError('')
        setAviso('')
        try {
            setPagoRegistrado(await api.obtener(id))
        } catch (e) {
            setError(e.message)
        }
    }

    async function abrirComprobante(id) {
        setError('')
        setAviso('')
        try {
            const pago = await api.obtener(id)
            if (pago.estado !== 'APLICADO') throw new Error('El pago no tiene un comprobante vigente.')
            setComprobante(pago)
        } catch (e) {
            setError(e.message)
        }
    }

    async function reversar(evento) {
        evento.preventDefault()
        const motivo = motivoReversion.trim()
        if (!motivo) return setError('El motivo del reverso es obligatorio.')
        setReversando(true)
        setError('')
        try {
            const actualizado = await api.reversar(pagoReversar.id, motivo)
            setPagoReversar(null)
            setPagoRegistrado(actualizado)
            setAviso('Pago reversado correctamente.')
            await cargarPagos(periodoId || actualizado.periodoId)
            try {
                const facturasPendientes = await api.opciones()
                if (Array.isArray(facturasPendientes)) setOpciones(facturasPendientes)
            } catch {
                setError('El pago fue reversado, pero no se pudieron actualizar las facturas pendientes.')
            }
        } catch (e) {
            setError(e.message)
        } finally {
            setReversando(false)
        }
    }

    return <div className="pagos">
        <div className="page-head">
            <div><h1>Pagos</h1><p className="subtitle">Registro y consulta de pagos</p></div>
            <button type="button" className="btn btn-primary" onClick={abrirFormulario}
                disabled={cargando || !opciones.length}>Registrar pago</button>
        </div>

        <section className="panel" aria-label="Listado de pagos por periodo">
            {cargando ? <p role="status">Consultando facturas pendientes…</p>
                : !error && !opciones.length && <p>No hay facturas pendientes disponibles para pago.</p>}
            {error && !formularioAbierto && !pagoReversar && !pagoRegistrado &&
                <p role="alert" className="aviso error">{error}</p>}
            {aviso && <p role="status" className="aviso">{aviso}</p>}
            <form className="pagos-filtros" onSubmit={consultar}>
                <div className="field"><label htmlFor="pago-periodo">Periodo</label>
                    <input id="pago-periodo" type="number" min="1" required value={periodoId}
                        onChange={e => setPeriodoId(e.target.value)} /></div>
                <button type="submit" className="btn btn-primary">Consultar</button>
            </form>
            {estadoLista && <p role="status">{estadoLista}</p>}
            {!estadoLista && <div className="pagos-tabla"><table>
                <thead><tr><th>ID</th><th>Factura</th><th>Periodo</th><th>Monto</th><th>Estado</th><th>Fecha</th><th>Acciones</th></tr></thead>
                <tbody>{visibles.map(item => <tr key={item.id}>
                    <td>{item.id}</td>
                    <td>{item.facturaId}</td>
                    <td>{item.periodoId}</td>
                    <td>{moneda.format(item.monto)}</td>
                    <td>{item.estado}</td>
                    <td>{formatearFecha(item.fechaPago)}</td>
                    <td><RowActionsMenu rowLabel={`pago ${item.id}`} actions={[
                        { label: 'Detalle', onSelect: () => abrirDetalle(item.id) },
                        item.estado === 'APLICADO' && { label: 'Comprobante', onSelect: () => abrirComprobante(item.id) },
                        item.estado === 'APLICADO' && { label: 'Reversar', danger: true, onSelect: () => abrirReversion(item) }
                    ]} /></td>
                </tr>)}</tbody>
            </table></div>}
            {!estadoLista && <ControlesPaginacion pagina={pagina} total={total} setIndice={setIndice} />}
        </section>

        {formularioAbierto && <Modal titulo="Registrar pago" ocupado={guardando}
            onCerrar={() => { setFormularioAbierto(false); setError('') }}>
            {error && <p role="alert" className="aviso error">{error}</p>}
            <form className="pago-formulario" onSubmit={registrar}>
                <div className="field"><label htmlFor="pago-factura">Factura pendiente</label>
                    <select id="pago-factura" value={facturaId} required
                        onChange={e => { setFacturaId(e.target.value); setError('') }}>
                        <option value="">Seleccione una factura</option>
                        {opciones.map(item => <option key={item.facturaId} value={item.facturaId}>
                            #{item.facturaId} - {item.identificacionEstudiante} - Periodo {item.periodoId}
                        </option>)}
                    </select></div>
                {factura && <dl className="pago-factura-seleccionada">
                    <div><dt>Estado</dt><dd>{factura.estado}</dd></div>
                    <div><dt>Monto por cancelar</dt><dd>{moneda.format(factura.total)}</dd></div>
                </dl>}
                <div className="pago-formulario-acciones">
                    <button type="submit" className="btn btn-primary" disabled={guardando || !factura}>
                        Registrar pago
                    </button>
                    <button type="button" className="btn btn-soft" disabled={guardando}
                        onClick={() => { setFormularioAbierto(false); setError('') }}>Cancelar</button>
                </div>
            </form>
        </Modal>}

        {pagoRegistrado && <Modal titulo="Detalle de pago" onCerrar={() => setPagoRegistrado(null)}>
            {error && <p role="alert" className="aviso error">{error}</p>}
            <DetallePago pago={pagoRegistrado} onReversar={() => abrirReversion(pagoRegistrado)} />
        </Modal>}

        {pagoReversar && <Modal titulo="Reversar pago" ocupado={reversando}
            onCerrar={() => { setPagoReversar(null); setError('') }}>
            {error && <p role="alert" className="aviso error">{error}</p>}
            <form className="pago-formulario" onSubmit={reversar}>
                <p>¿Confirma el reverso del pago #{pagoReversar.id} por {moneda.format(pagoReversar.monto)}?</p>
                <div className="field"><label htmlFor="pago-motivo-reversion">Motivo</label>
                    <textarea id="pago-motivo-reversion" value={motivoReversion} required maxLength={500}
                        onChange={e => setMotivoReversion(e.target.value)} /></div>
                <div className="pago-formulario-acciones">
                    <button type="submit" className="btn btn-danger" disabled={reversando}>Confirmar reverso</button>
                    <button type="button" className="btn btn-soft" disabled={reversando}
                        onClick={() => { setPagoReversar(null); setError('') }}>Cancelar</button>
                </div>
            </form>
        </Modal>}

        {comprobante && <Modal titulo="Comprobante de pago" onCerrar={() => setComprobante(null)}>
            <ComprobantePago pago={comprobante} />
        </Modal>}
    </div>
}
