const ruta = '/gateway/fin/pago'

export const pagosApi = cliente => ({
    listar: periodoId => cliente.request(`${ruta}?periodoId=${encodeURIComponent(periodoId)}`),
    opciones: () => cliente.request(`${ruta}/opciones`),
    obtener: id => cliente.request(`${ruta}/${id}`),
    crear: (facturaId, monto) => cliente.request(ruta, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ facturaId, monto })
    }),
    reversar: (id, motivo) => cliente.request(`${ruta}/${id}/reversar`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ motivo })
    })
})
