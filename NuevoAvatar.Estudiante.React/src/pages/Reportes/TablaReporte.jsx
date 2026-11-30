import { useState } from 'react'
import { paginar } from '../../../../../web/ramses/src/modulos-api.js'

function exportarCsv(nombre, encabezados, filas) {
    function celda(valor) {
        const texto = String(valor ?? '')
        const seguro = /^[\s]*[=+@-]|^[\t\r\n]/.test(texto) ? "'" + texto : texto
        return '"' + seguro.replaceAll('"', '""') + '"'
    }
    const csv = [encabezados, ...filas].map(fila => fila.map(celda).join(',')).join('\r\n')
    const url = URL.createObjectURL(new Blob(['\uFEFF', csv], { type: 'text/csv;charset=utf-8' }))
    const enlace = document.createElement('a')
    enlace.href = url
    enlace.download = nombre + '.csv'
    enlace.click()
    setTimeout(() => URL.revokeObjectURL(url), 1000)
}

function imprimirPdf(titulo, encabezados, filas) {
    const marco = document.createElement('iframe')
    marco.title = titulo
    marco.style.cssText = 'position:fixed;width:0;height:0;border:0'
    document.body.append(marco)
    const ventana = marco.contentWindow
    const documento = ventana.document
    documento.title = titulo
    const encabezado = documento.createElement('h1')
    encabezado.textContent = titulo
    const estilo = documento.createElement('style')
    estilo.textContent = 'body{font:12pt sans-serif}table{border-collapse:collapse;width:100%}td,th{border:1px solid #888;padding:6px;text-align:left}tr{break-inside:avoid}'
    documento.head.append(estilo)
    const tabla = documento.createElement('table')
    const cabecera = tabla.createTHead().insertRow()
    for (const texto of encabezados) {
        const columna = documento.createElement('th')
        columna.textContent = texto
        cabecera.append(columna)
    }
    const cuerpo = tabla.createTBody()
    for (const fila of filas) {
        const renglon = cuerpo.insertRow()
        for (const valor of fila) renglon.insertCell().textContent = valor ?? ''
    }
    documento.body.append(encabezado, tabla)
    ventana.addEventListener('afterprint', () => marco.remove(), { once: true })
    ventana.focus()
    ventana.print()
}

export function TablaReporte({ titulo, columnas, filas, identificar, auditarExportacion }) {
    const [pagina, setPagina] = useState(0)
    const [orden, setOrden] = useState({ indice: 0, direccion: 1 })
    const [error, setError] = useState('')
    const [exportando, setExportando] = useState(false)
    const colacion = new Intl.Collator('es', { numeric: true })
    const valores = columnas.map(columna => columna.valor)
    const encabezados = columnas.map(columna => columna.titulo)
    const ordenadas = [...filas].sort((a, b) =>
        orden.direccion * colacion.compare(valores[orden.indice](a) ?? '', valores[orden.indice](b) ?? '')
    )
    const paginaActual = paginar(ordenadas, pagina)
    const paginas = Math.ceil(paginaActual.total / paginaActual.size)

    async function exportar(formato) {
        setError('')
        setExportando(true)
        try {
            await auditarExportacion(formato)
            const datos = ordenadas.map(fila => valores.map(valor => valor(fila)))
            if (formato === 'csv') exportarCsv(titulo, encabezados, datos)
            else imprimirPdf(titulo, encabezados, datos)
        } catch (fallo) {
            setError(fallo.message || 'No se pudo exportar el reporte.')
        } finally {
            setExportando(false)
        }
    }

    if (!filas.length) return <p role="status">No hay resultados para la selección.</p>
    return <>
        <div className="profile-actions">
            <button className="btn btn-soft" type="button" disabled={exportando} onClick={() => exportar('csv')}>Exportar CSV</button>
            <button className="btn btn-soft" type="button" disabled={exportando} onClick={() => exportar('pdf')}>Imprimir o guardar PDF</button>
        </div>
        {error && <p role="alert" className="status status-danger">{error}</p>}
        <div className="table-wrap">
            <table aria-label={titulo}>
                <thead><tr>{columnas.map((columna, indice) => <th key={columna.titulo}
                    aria-sort={orden.indice === indice ? (orden.direccion === 1 ? 'ascending' : 'descending') : 'none'}>
                    <button className="btn btn-soft" type="button" onClick={() => {
                        setOrden({ indice, direccion: orden.indice === indice ? -orden.direccion : 1 })
                        setPagina(0)
                    }}>{columna.titulo}</button>
                </th>)}</tr></thead>
                <tbody>{paginaActual.items.map(fila => <tr key={identificar(fila)}>
                    {columnas.map(columna => <td key={columna.titulo}>{columna.valor(fila) ?? '—'}</td>)}
                </tr>)}</tbody>
            </table>
        </div>
        <div className="profile-actions">
            <button className="btn btn-soft" type="button" disabled={paginaActual.page === 0}
                onClick={() => setPagina(paginaActual.page - 1)}>Anterior</button>
            <span role="status">Página {paginaActual.page + 1} de {paginas} · {paginaActual.total} resultados</span>
            <button className="btn btn-soft" type="button" disabled={paginaActual.page + 1 >= paginas}
                onClick={() => setPagina(paginaActual.page + 1)}>Siguiente</button>
        </div>
    </>
}
