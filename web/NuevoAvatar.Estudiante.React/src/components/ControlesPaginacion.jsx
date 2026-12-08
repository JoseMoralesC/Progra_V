export function ControlesPaginacion({ pagina, total, setIndice }) {
    if (total <= 1) return null
    return <nav className="instituciones-paginas" aria-label="Paginación del listado">
        <button type="button" className="btn btn-soft" disabled={pagina === 0}
            onClick={() => setIndice(pagina - 1)}>Anterior</button>
        <span>Página {pagina + 1} de {total}</span>
        <button type="button" className="btn btn-soft" disabled={pagina + 1 === total}
            onClick={() => setIndice(pagina + 1)}>Siguiente</button>
    </nav>
}
