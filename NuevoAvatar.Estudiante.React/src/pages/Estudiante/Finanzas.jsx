import { useEffect, useState } from 'react'
import { useAuth } from '../../context/AuthContext'
import { Modal } from '../../components/Modal'
import { obtenerFacturaPropia, obtenerFacturasPropias, obtenerPagosPropios } from '../../services/api'
import './finanzas.css'

const estados = ['', 'PENDIENTE', 'PAGADA', 'ANULADA']

function mensajeError(error) {
    if (error?.status === 401) return 'Tu sesión expiró. Inicia sesión nuevamente.'
    if (error?.status === 403) return 'Tu sesión no tiene permiso para consultar estas facturas.'
    if (error?.status === 404) return 'No hay un expediente vinculado a tu sesión.'
    if (error?.status === 409) return 'El vínculo de tu sesión con el expediente es inconsistente.'
    if (error?.status === 0 || error?.status >= 500) return 'El servicio financiero no está disponible.'
    return 'No fue posible consultar tus facturas.'
}

function moneda(valor) {
    if (valor === null || valor === undefined || valor === '') return 'No disponible'
    const numero = Number(valor)
    if (!Number.isFinite(numero)) return 'No disponible'
    return new Intl.NumberFormat('es-CR', { style: 'currency', currency: 'CRC' }).format(numero)
}

function estadoConciliacion(pago) {
    if (pago.estadoConciliacion === 'RECUPERACION_PENDIENTE') {
        if (pago.tipoOperacionPendiente === 'PAGO') return 'Aplicación de pago pendiente'
        if (pago.tipoOperacionPendiente === 'REVERSO') return 'Reverso pendiente'
        return 'Actualización pendiente'
    }
    if (pago.estadoConciliacion === 'SINCRONIZADO') return 'Sincronizado'
    return pago.estadoConciliacion || 'No disponible'
}

function fecha(valor) {
    if (!valor) return 'No disponible'
    const momento = new Date(valor)
    return Number.isNaN(momento.getTime()) ? 'No disponible'
        : new Intl.DateTimeFormat('es-CR', { dateStyle: 'medium', timeStyle: 'short' }).format(momento)
}

function mensajeDetalle(error, documento) {
    if (error?.status === 404) return `No encontramos ${documento} entre tus documentos.`
    return mensajeError(error)
}

function DetalleFinanciero({ detalle, onReintentarPagos }) {
    const factura = detalle.factura
    if (detalle.cargandoFactura) return <p role="status">Consultando el detalle de la factura…</p>
    if (detalle.errorFactura) return <p role="alert">{detalle.errorFactura}</p>
    if (!factura) return null

    const conciliacionPendiente = detalle.pagos.some(pago => pago.estadoConciliacion === 'RECUPERACION_PENDIENTE')
    return <div className="finanzas-detalle">
        <dl className="finanzas-resumen">
            <div><dt>Factura</dt><dd>#{factura.id}</dd></div>
            <div><dt>Periodo</dt><dd>{factura.periodoId}</dd></div>
            <div><dt>Fecha</dt><dd>{fecha(factura.fechaFactura)}</dd></div>
            <div><dt>Estado persistido</dt><dd>{factura.estado}</dd></div>
        </dl>

        <section aria-labelledby="conceptos-title">
            <h3 id="conceptos-title">Conceptos</h3>
            {!Array.isArray(factura.detalles) || factura.detalles.length === 0
                ? <p>No hay conceptos registrados.</p>
                : <div className="finanzas-tabla"><table>
                    <thead><tr><th>Concepto</th><th>Monto</th></tr></thead>
                    <tbody>{factura.detalles.map(item => <tr key={item.id}>
                        <td>{item.descripcion}</td><td>{moneda(item.monto)}</td>
                    </tr>)}</tbody>
                </table></div>}
        </section>

        <dl className="finanzas-totales">
            <div><dt>Subtotal</dt><dd>{moneda(factura.subtotal)}</dd></div>
            <div><dt>Impuesto</dt><dd>{moneda(factura.impuesto)}</dd></div>
            <div><dt>Total</dt><dd>{moneda(factura.total)}</dd></div>
        </dl>

        <section aria-labelledby="pagos-title">
            <h3 id="pagos-title">Pagos vinculados</h3>
            {detalle.cargandoPagos ? <p role="status">Consultando pagos…</p>
                : detalle.errorPagos ? <div role="alert"><p>{detalle.errorPagos}</p>
                    <button className="btn btn-soft" type="button" onClick={onReintentarPagos}>Reintentar</button></div>
                    : detalle.pagos.length === 0 ? <p>No hay pagos registrados para esta factura.</p>
                        : <div className="finanzas-tabla"><table>
                            <thead><tr><th>Pago</th><th>Fecha</th><th>Monto</th><th>Estado</th><th>Conciliación</th><th>Motivo</th></tr></thead>
                            <tbody>{detalle.pagos.map(pago => <tr key={pago.id}>
                                <td>#{pago.id}</td><td>{fecha(pago.fechaPago)}</td><td>{moneda(pago.monto)}</td>
                                <td>{pago.estado === 'ANULADO' ? 'ANULADO (reversado)' : pago.estado}</td>
                                <td>{estadoConciliacion(pago)}</td>
                                <td>{pago.motivoReversion || '—'}</td>
                            </tr>)}</tbody>
                        </table></div>}
            {conciliacionPendiente && <p className="finanzas-pendiente" role="status">
                Hay una operación pendiente de sincronizar con Factura. El estado del pago y la conciliación se muestran por separado.
            </p>}
        </section>
    </div>
}

export default function Finanzas() {
    const { authorizedFetch } = useAuth()
    const [facturas, setFacturas] = useState([])
    const [periodos, setPeriodos] = useState([])
    const [periodoId, setPeriodoId] = useState('')
    const [estado, setEstado] = useState('')
    const [cargando, setCargando] = useState(true)
    const [error, setError] = useState('')
    const [intento, setIntento] = useState(0)
    const [detalle, setDetalle] = useState(null)

    useEffect(() => {
        let vigente = true
        authorizedFetch(token => obtenerFacturasPropias({ periodoId, estado }, token))
            .then(datos => {
                if (!vigente) return
                if (!Array.isArray(datos)) throw new Error('Respuesta de facturas inválida.')
                setFacturas(datos)
                setPeriodos(actuales => [...new Set([
                    ...actuales,
                    ...datos.map(item => item.periodoId).filter(Boolean)
                ])].sort((a, b) => Number(b) - Number(a)))
            })
            .catch(fallo => {
                if (vigente) {
                    setFacturas([])
                    setError(mensajeError(fallo))
                }
            })
            .finally(() => { if (vigente) setCargando(false) })
        return () => { vigente = false }
    }, [authorizedFetch, estado, intento, periodoId])

    function cambiarPeriodo(valor) {
        setCargando(true)
        setError('')
        setPeriodoId(valor)
    }

    function cambiarEstado(valor) {
        setCargando(true)
        setError('')
        setEstado(valor)
    }

    function reintentarLista() {
        setCargando(true)
        setError('')
        setIntento(valor => valor + 1)
    }

    async function cargarDetalle(facturaId) {
        setDetalle({ facturaId, factura: null, pagos: [], cargandoFactura: true,
            cargandoPagos: true, errorFactura: '', errorPagos: '' })
        const [resultadoFactura, resultadoPagos] = await Promise.allSettled([
            authorizedFetch(token => obtenerFacturaPropia(facturaId, token)),
            authorizedFetch(token => obtenerPagosPropios(facturaId, token))
        ])
        setDetalle(actual => {
            if (!actual || actual.facturaId !== facturaId) return actual
            const facturaValida = resultadoFactura.status === 'fulfilled' && resultadoFactura.value
            const pagosValidos = resultadoPagos.status === 'fulfilled' && Array.isArray(resultadoPagos.value)
            return {
                ...actual,
                factura: facturaValida ? resultadoFactura.value : null,
                pagos: pagosValidos ? resultadoPagos.value : [],
                cargandoFactura: false,
                cargandoPagos: false,
                errorFactura: facturaValida ? '' : mensajeDetalle(resultadoFactura.reason, 'esta factura'),
                errorPagos: pagosValidos ? '' : mensajeDetalle(resultadoPagos.reason, 'los pagos vinculados')
            }
        })
    }

    async function reintentarPagos() {
        if (!detalle || detalle.cargandoPagos) return
        const facturaId = detalle.facturaId
        setDetalle(actual => ({ ...actual, cargandoPagos: true, errorPagos: '' }))
        try {
            const pagos = await authorizedFetch(token => obtenerPagosPropios(facturaId, token))
            if (!Array.isArray(pagos)) throw new Error('Respuesta de pagos inválida.')
            setDetalle(actual => actual?.facturaId === facturaId
                ? { ...actual, pagos, cargandoPagos: false, errorPagos: '' } : actual)
        } catch (fallo) {
            setDetalle(actual => actual?.facturaId === facturaId
                ? { ...actual, pagos: [], cargandoPagos: false,
                    errorPagos: mensajeDetalle(fallo, 'los pagos vinculados') } : actual)
        }
    }

    return (
        <section className="finanzas-estudiante" aria-labelledby="finanzas-title">
            <div className="page-head">
                <div>
                    <h2 id="finanzas-title">Mis facturas y pagos</h2>
                    <p className="subtitle">Consulta las facturas asociadas a tu expediente.</p>
                </div>
            </div>

            <section className="panel">
                <div className="finanzas-filtros" aria-label="Filtros de mis facturas">
                    <label className="field">
                        <span>Periodo</span>
                        <select value={periodoId} onChange={evento => cambiarPeriodo(evento.target.value)}>
                            <option value="">Todos</option>
                            {periodos.map(periodo => <option key={periodo} value={periodo}>Periodo {periodo}</option>)}
                        </select>
                    </label>
                    <label className="field">
                        <span>Estado</span>
                        <select value={estado} onChange={evento => cambiarEstado(evento.target.value)}>
                            {estados.map(valor => <option key={valor || 'TODOS'} value={valor}>{valor || 'Todos'}</option>)}
                        </select>
                    </label>
                </div>

                {cargando ? <p role="status">Consultando tus facturas…</p>
                    : error ? <div role="alert"><p>{error}</p><button className="btn btn-soft" type="button"
                        onClick={reintentarLista}>Reintentar</button></div>
                        : facturas.length === 0 ? <p>No hay facturas que coincidan con los filtros seleccionados.</p>
                            : <div className="finanzas-tabla">
                                <table>
                                    <thead><tr><th>Factura</th><th>Periodo</th><th>Fecha</th><th>Total</th><th>Estado</th><th>Acción</th></tr></thead>
                                    <tbody>{facturas.map(item => <tr key={item.id}>
                                        <td>#{item.id}</td><td>{item.periodoId}</td><td>{fecha(item.fechaFactura)}</td>
                                        <td>{moneda(item.total)}</td><td>{item.estado}</td><td>
                                            <button className="btn btn-soft" type="button" onClick={() => cargarDetalle(item.id)}>
                                                Ver detalle
                                            </button>
                                        </td>
                                    </tr>)}</tbody>
                                </table>
                            </div>}
            </section>
            {detalle && <Modal titulo={`Detalle de factura #${detalle.facturaId}`} onCerrar={() => setDetalle(null)}>
                <DetalleFinanciero detalle={detalle} onReintentarPagos={reintentarPagos} />
            </Modal>}
        </section>
    )
}
