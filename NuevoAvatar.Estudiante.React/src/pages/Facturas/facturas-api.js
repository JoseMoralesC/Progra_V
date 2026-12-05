const ruta = '/gateway/fin/factura'

export const facturasApi = cliente => ({
    listar: filtros => {
        const parametros = new URLSearchParams()
        for (const campo of ['periodoId', 'estudiante', 'estado']) {
            const valor = String(filtros[campo] ?? '').trim()
            if (valor) parametros.set(campo, valor)
        }
        return cliente.request(parametros.size ? `${ruta}?${parametros}` : ruta)
    },
    opciones: () => cliente.request(`${ruta}/opciones`),
    obtener: id => cliente.request(`${ruta}/${id}`),
    crear: matriculaId => cliente.request(ruta, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ matriculaId })
    }),
    reversar: (id, motivo) => cliente.request(`${ruta}/${id}/reversar`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ motivo })
    })
})
