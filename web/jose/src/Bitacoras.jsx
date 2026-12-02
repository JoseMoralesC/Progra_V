import React, { useCallback, useEffect, useState } from 'react';
import { Modal } from '../../ramses/src/Modal.jsx';

const vacios = { desde: '', hasta: '', usuario: '', accion: '', modulo: '', orden: 'desc' };
const modulos = [
  ['SESION', 'Autenticación'], ['ADM3', 'Inicio'], ['ADM4', 'Usuarios'], ['ADM5', 'Roles'],
  ['ADM6', 'Parámetros'], ['ADM7', 'Módulos'], ['ADM8', 'Instituciones'], ['ADM9', 'Carreras'],
  ['ADM10', 'Cursos'], ['ADM11', 'Profesores'], ['ADM12', 'Periodos'], ['ADM13', 'Grupos'],
  ['ADM14', 'Prematrículas'], ['ADM15', 'Matrículas'], ['ADM16', 'Expedientes'], ['ADM17', 'Notas'],
  ['ADM18', 'Historial académico'], ['ADM19', 'Listados'], ['ADM20', 'Facturas'], ['ADM21', 'Pagos'],
  ['ADM22', 'Notificaciones'], ['ADM23', 'Bitácoras'], ['SIN_CLASIFICAR', 'Sin clasificar']
];

// Las descripciones existentes guardan JSON embebido en varios formatos.
function leerJson(texto, marca) {
  const posicion = texto.indexOf(marca);
  if (posicion < 0) return undefined;
  const contenido = texto.slice(posicion + marca.length).trimStart();
  if (contenido.startsWith('null')) return null;
  if (!['{', '['].includes(contenido[0])) return undefined;
  let profundidad = 0, cadena = false, escape = false;
  for (let i = 0; i < contenido.length; i++) {
    const caracter = contenido[i];
    if (cadena) {
      if (escape) escape = false;
      else if (caracter === '\\') escape = true;
      else if (caracter === '"') cadena = false;
    } else if (caracter === '"') cadena = true;
    else if (caracter === '{' || caracter === '[') profundidad++;
    else if (caracter === '}' || caracter === ']') {
      profundidad--;
      if (!profundidad) {
        try { return JSON.parse(contenido.slice(0, i + 1)); } catch { return undefined; }
      }
    }
  }
  return undefined;
}

function cambios(descripcion) {
  const conjunto = leerJson(descripcion, 'JSON: ');
  if (conjunto && typeof conjunto === 'object' && ('anterior' in conjunto || 'actual' in conjunto))
    return { anterior: conjunto.anterior, actual: conjunto.actual };
  return { anterior: leerJson(descripcion, 'JSON anterior: '),
    actual: leerJson(descripcion, 'JSON actual: ') ?? leerJson(descripcion, 'JSON nuevo: ') };
}

function EstadoJson({ titulo, valor }) {
  return <section><h3>{titulo}</h3>{valor === undefined ? <p>No disponible para esta operación.</p> :
    <pre style={{ whiteSpace: 'pre-wrap', overflowWrap: 'anywhere', maxHeight: '35vh', overflow: 'auto' }}>{JSON.stringify(valor, null, 2)}</pre>}</section>;
}

export function Bitacoras({ cliente }) {
  const [form, setForm] = useState(vacios), [filtros, setFiltros] = useState(vacios);
  const [pagina, setPagina] = useState(0), [corte, setCorte] = useState(null);
  const [datos, setDatos] = useState({ items: [], total: 0, size: 25 });
  const [error, setError] = useState(''), [cargando, setCargando] = useState(true), [detalle, setDetalle] = useState(null);
  const cargar = useCallback(async (paginaSolicitada, filtrosSolicitados, corteSolicitado) => {
    setCargando(true); setError('');
    const parametros = new URLSearchParams({ page: String(paginaSolicitada), size: '25' });
    for (const [clave, valor] of Object.entries(filtrosSolicitados)) if (valor.trim()) parametros.set(clave, valor.trim());
    if (corteSolicitado !== null) parametros.set('hastaId', String(corteSolicitado));
    try {
      const respuesta = await cliente.request(`/gateway/auditoria/bitacoras?${parametros}`);
      setDatos(respuesta); setPagina(paginaSolicitada); setCorte(respuesta.hastaId);
    } catch (e) { setDatos({ items: [], total: 0, size: 25 }); setPagina(0); setCorte(null); setError(e.message); }
    finally { setCargando(false); }
  }, [cliente]);
  useEffect(() => { cargar(0, vacios, null); }, [cargar]);
  function buscar(e) {
    e.preventDefault();
    if (form.desde && form.hasta && form.desde > form.hasta) return setError('La fecha inicial no puede ser posterior a la fecha final.');
    setFiltros(form); cargar(0, form, null);
  }
  const estados = detalle ? cambios(detalle.descripcion || '') : null;
  return <section>
    <div className="page-head"><div><h1>Consulta de bitácoras</h1><p>Consulta los eventos registrados por el sistema.</p></div></div>
    <form onSubmit={buscar}>
      <div className="filters">
        <label className="field">Desde<input type="date" value={form.desde} onChange={e => setForm({ ...form, desde: e.target.value })}/></label>
        <label className="field">Hasta<input type="date" value={form.hasta} onChange={e => setForm({ ...form, hasta: e.target.value })}/></label>
        <label className="field">Usuario<input value={form.usuario} maxLength="200" placeholder="Correo completo" onChange={e => setForm({ ...form, usuario: e.target.value })}/></label>
        <label className="field">Acción<select value={form.accion} onChange={e => setForm({ ...form, accion: e.target.value })}><option value="">Todas</option>{['Acceso', 'Consulta', 'Registro', 'Actualización', 'Eliminación', 'Envío', 'Sesión', 'Error', 'Evento'].map(a => <option key={a}>{a}</option>)}</select></label>
        <label className="field">Módulo<select value={form.modulo} onChange={e => setForm({ ...form, modulo: e.target.value })}><option value="">Todos</option>{modulos.map(([id, nombre]) => <option key={id} value={id}>{nombre}</option>)}</select></label>
        <label className="field">Orden<select value={form.orden} onChange={e => setForm({ ...form, orden: e.target.value })}><option value="desc">Más recientes primero</option><option value="asc">Más antiguos primero</option></select></label>
      </div>
      <div className="acciones"><button className="btn btn-primary" disabled={cargando}>Buscar</button><button type="button" className="btn btn-soft" disabled={cargando} onClick={() => { setForm(vacios); setFiltros(vacios); cargar(0, vacios, null); }}>Limpiar filtros</button></div>
    </form>
    {error && <p role="alert" className="aviso error">{error}</p>}
    <div className="panel"><table><thead><tr><th>Fecha</th><th>Usuario</th><th>Acción</th><th>Módulo</th><th>Resultado</th><th>Detalle</th></tr></thead><tbody>{datos.items.map(item => <tr key={item.idBitacora}><td>{new Date(item.fechaHora).toLocaleString('es-CR')}</td><td>{item.usuario}</td><td>{item.accion}</td><td>{item.modulo}</td><td>{item.resultado}</td><td><button className="btn btn-soft" onClick={() => setDetalle(item)}>Ver detalle</button></td></tr>)}</tbody></table>
      {cargando ? <p role="status">Cargando bitácoras…</p> : !datos.items.length && <p>No hay eventos para mostrar.</p>}
      <div className="acciones"><button className="btn btn-soft" disabled={cargando || pagina === 0} onClick={() => cargar(pagina - 1, filtros, corte)}>Anterior</button><span>Página {pagina + 1} · {datos.total} registros</span><button className="btn btn-soft" disabled={cargando || (pagina + 1) * datos.size >= datos.total} onClick={() => cargar(pagina + 1, filtros, corte)}>Siguiente</button></div>
    </div>
    {detalle && <Modal titulo="Detalle de bitácora" onClose={() => setDetalle(null)} actions={<button className="btn btn-soft" onClick={() => setDetalle(null)}>Cerrar</button>}><p><strong>Usuario:</strong> {detalle.usuario}</p><p><strong>Fecha:</strong> {new Date(detalle.fechaHora).toLocaleString('es-CR')}</p><p><strong>Descripción:</strong> {detalle.descripcion}</p><EstadoJson titulo="Antes" valor={estados.anterior}/><EstadoJson titulo="Después" valor={estados.actual}/></Modal>}
  </section>;
}
