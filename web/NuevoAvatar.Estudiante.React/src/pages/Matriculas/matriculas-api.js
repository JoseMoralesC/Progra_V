export const matriculasApi = cliente => ({
    estudiantes: () => cliente.request('/gateway/admin/carga/expedientes'),
    cursos: () => cliente.request('/gateway/admin/carga/cursos'),
    periodos: () => cliente.request('/gateway/admin/carga/periodos'),
    grupos: () => cliente.request('/gateway/admin/grupo'),
    listar: (cursoId, grupoId) => {
        const parametros = new URLSearchParams({ cursoId: String(cursoId), grupoId: String(grupoId) })
        return cliente.request(`/gateway/mat/matricula?${parametros.toString()}`)
    },
    registrar: datos => cliente.request('/gateway/mat/matricula', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
            identificacionEstudiante: datos.identificacionEstudiante,
            cursoId: datos.cursoId,
            grupoId: datos.grupoId,
            periodoId: datos.periodoId
        })
    })
})
