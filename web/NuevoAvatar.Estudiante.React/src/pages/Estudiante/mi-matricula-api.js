const OPCIONES = '/gateway/mat/matricula/propia/opciones'
const PROPIAS = '/gateway/mat/matricula/propia'

export const miMatriculaApi = cliente => ({
    opciones: () => cliente.request(OPCIONES),
    propias: () => cliente.request(PROPIAS),
    registrar: ({ cursoId, grupoId }) => cliente.request(PROPIAS, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ cursoId, grupoId })
    })
})
