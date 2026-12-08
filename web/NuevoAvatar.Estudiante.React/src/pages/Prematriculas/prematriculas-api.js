const ruta = '/gateway/mat/prematricula'

export const prematriculasApi = cliente => ({
    listar: filtros => {
        const parametros = new URLSearchParams()
        for (const campo of ['periodoId', 'carreraId', 'cursoId', 'estudiante']) {
            const valor = String(filtros[campo] ?? '').trim()
            if (valor) parametros.set(campo, valor)
        }
        return cliente.request(parametros.size ? `${ruta}?${parametros}` : ruta)
    },
    opciones: () => cliente.request(`${ruta}/opciones`),
    obtener: id => cliente.request(`${ruta}/${id}`),
    crear: datos => cliente.request(ruta, {
        method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(datos)
    }),
    modificar: (id, datos) => cliente.request(`${ruta}/${id}`, {
        method: 'PUT', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(datos)
    }),
    eliminar: id => cliente.request(`${ruta}/${id}`, { method: 'DELETE' })
})
