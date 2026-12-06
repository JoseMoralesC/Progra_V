import { useEffect, useState } from 'react'

const maximo = 15

export function usePaginacion(cliente, registros) {
    const [tamano, setTamano] = useState(maximo)
    const [indice, setIndice] = useState(0)

    useEffect(() => {
        let vigente = true
        cliente.request('/gateway/admin/configuracion/paginacion').then(parametro => {
            const valor = Number(parametro?.valor)
            if (vigente && Number.isInteger(valor) && valor > 0) setTamano(Math.min(valor, maximo))
        }).catch(() => { if (vigente) setTamano(maximo) })
        return () => { vigente = false }
    }, [cliente])

    const total = Math.max(1, Math.ceil(registros.length / tamano))
    const pagina = Math.min(indice, total - 1)
    return {
        pagina, total, setIndice, tamano,
        visibles: registros.slice(pagina * tamano, (pagina + 1) * tamano)
    }
}
