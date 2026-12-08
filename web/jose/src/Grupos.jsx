import React, { useCallback, useEffect, useMemo, useState } from 'react';
import { Modal } from '../../ramses/src/Modal.jsx';
import { RowActionsMenu } from '../../NuevoAvatar.Estudiante.React/src/components/RowActionsMenu.jsx';

const ruta = '/gateway/admin/grupo';
const vacio = { numeroGrupo: '', cursoId: '', profesorId: '', periodoId: '', horario: '', cupo: '' };

export function Grupos({ cliente, usuario }) {
  const esProfesor = usuario?.rol === 'PROFESOR';
  const [grupos, setGrupos] = useState([]), [cursos, setCursos] = useState([]);
  const [profesores, setProfesores] = useState([]), [periodos, setPeriodos] = useState([]);
  const [filtro, setFiltro] = useState({ cursoId: '', periodoId: '' });
  const [form, setForm] = useState(vacio), [modal, setModal] = useState('');
  const [error, setError] = useState(''), [mensaje, setMensaje] = useState(''), [cargando, setCargando] = useState(true);
  const cargar = useCallback(async () => {
    setCargando(true);
    try {
      const [g, c, p, primera] = await Promise.all([
        cliente.request(ruta), cliente.request('/gateway/admin/carga/cursos'),
        cliente.request('/gateway/admin/carga/periodos'),
        esProfesor ? Promise.resolve({ items: [{ id: usuario.profesorId, nombreCompleto: usuario.nombre }], size: 15, total: 1 }) : cliente.request('/gateway/admin/carga/profesores?page=0&size=15')
      ]);
      const docentes = [...primera.items];
      for (let pagina = 1; pagina * primera.size < primera.total; pagina++) {
        const siguiente = await cliente.request(`/gateway/admin/carga/profesores?page=${pagina}&size=${primera.size}`);
        docentes.push(...siguiente.items);
      }
      setGrupos(g); setCursos(c); setPeriodos(p); setProfesores(docentes); setError('');
    } catch (e) { setError(e.message); }
    finally { setCargando(false); }
  }, [cliente, esProfesor, usuario.profesorId, usuario.nombre]);
  useEffect(() => { cargar(); }, [cargar]);
  const visibles = useMemo(() => grupos.filter(g => (!filtro.cursoId || String(g.cursoId) === filtro.cursoId) &&
    (!filtro.periodoId || String(g.periodoId) === filtro.periodoId)), [grupos, filtro]);
  const nombreCurso = id => cursos.find(c => c.cursoId === id)?.nombre || `Curso ${id}`;
  const nombreProfesor = id => profesores.find(p => p.id === id)?.nombreCompleto || `Profesor ${id}`;
  const nombrePeriodo = id => { const p = periodos.find(x => x.periodoId === id); return p ? `${p.anio}-${p.numeroPeriodo}` : `Periodo ${id}`; };
  const abrir = grupo => { setForm(grupo ? { ...grupo } : { ...vacio, profesorId: esProfesor ? usuario.profesorId : '' }); setError(''); setMensaje(''); setModal(grupo ? 'editar' : 'crear'); };
  async function guardar(e) {
    e.preventDefault(); setError('');
    const datos = { ...form, numeroGrupo: Number(form.numeroGrupo), cursoId: Number(form.cursoId), profesorId: Number(form.profesorId), periodoId: Number(form.periodoId), cupo: Number(form.cupo), horario: form.horario.trim() };
    if ([datos.numeroGrupo, datos.cursoId, datos.profesorId, datos.periodoId, datos.cupo].some(x => !Number.isInteger(x) || x <= 0)) return setError('Completa todos los campos con valores válidos.');
    if (!/^([01]\d|2[0-3]):[0-5]\d-([01]\d|2[0-3]):[0-5]\d$/.test(datos.horario) || datos.horario.slice(0, 5) >= datos.horario.slice(6)) return setError('Usa un horario válido en formato HH:mm-HH:mm.');
    try {
      await cliente.request(modal === 'crear' ? ruta : `${ruta}/${form.grupoId}`, { method: modal === 'crear' ? 'POST' : 'PUT', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(datos) });
      setModal(''); setMensaje('Grupo guardado correctamente.'); await cargar();
    } catch (e) { setError(e.message); }
  }
  async function eliminar() {
    try { await cliente.request(`${ruta}/${form.grupoId}`, { method: 'DELETE' }); setModal(''); setMensaje('Grupo eliminado correctamente.'); await cargar(); }
    catch (e) { setError(e.message); }
  }
  return <section>
    <div className="page-head"><div><h1>Mantenimiento de grupos</h1><p>Grupos por curso y periodo.</p></div><button className="btn btn-primary" onClick={() => abrir()}>Nuevo grupo</button></div>
    <div className="filters"><label className="field">Curso<select value={filtro.cursoId} onChange={e => setFiltro({ ...filtro, cursoId: e.target.value })}><option value="">Todos</option>{cursos.map(c => <option key={c.cursoId} value={c.cursoId}>{c.nombre}</option>)}</select></label><label className="field">Periodo<select value={filtro.periodoId} onChange={e => setFiltro({ ...filtro, periodoId: e.target.value })}><option value="">Todos</option>{periodos.map(p => <option key={p.periodoId} value={p.periodoId}>{p.anio}-{p.numeroPeriodo}</option>)}</select></label></div>
    {!modal && error && <p role="alert" className="aviso error">{error}</p>}{mensaje && <p role="status" className="aviso">{mensaje}</p>}
    <div className="panel"><table><thead><tr><th>Número</th><th>Curso</th><th>Periodo</th><th>Profesor</th><th>Horario</th><th>Cupo</th><th>Acciones</th></tr></thead><tbody>{visibles.map(g => <tr key={g.grupoId}><td>{g.numeroGrupo}</td><td>{nombreCurso(g.cursoId)}</td><td>{nombrePeriodo(g.periodoId)}</td><td>{nombreProfesor(g.profesorId)}</td><td>{g.horario}</td><td>{g.cupo}</td><td><RowActionsMenu rowLabel={`Grupo ${g.numeroGrupo}`} actions={[{ label: 'Editar', onSelect: () => abrir(g) }, { label: 'Eliminar', danger: true, onSelect: () => { abrir(g); setModal('eliminar'); } }]} /></td></tr>)}</tbody></table>{cargando ? <p role="status">Cargando grupos…</p> : !visibles.length && <p>No hay grupos para mostrar.</p>}</div>
    {(modal === 'crear' || modal === 'editar') && <Modal titulo={modal === 'crear' ? 'Crear grupo' : 'Editar grupo'} error={error} onClose={() => setModal('')} actions={<><button className="btn btn-soft" onClick={() => setModal('')}>Cancelar</button><button className="btn btn-primary" form="form-grupo" type="submit">Guardar</button></>}><form id="form-grupo" onSubmit={guardar} className="form-grid">
      <label className="field">Número único de grupo<input type="number" min="1" required value={form.numeroGrupo} onChange={e => setForm({ ...form, numeroGrupo: e.target.value })}/></label>
      <label className="field">Curso<select required value={form.cursoId} onChange={e => setForm({ ...form, cursoId: e.target.value })}><option value="">Seleccionar</option>{cursos.map(c => <option key={c.cursoId} value={c.cursoId}>{c.nombre}</option>)}</select></label>
      <label className="field">Profesor<select required disabled={esProfesor} value={form.profesorId} onChange={e => setForm({ ...form, profesorId: e.target.value })}><option value="">Seleccionar</option>{profesores.map(p => <option key={p.id} value={p.id}>{p.nombreCompleto}</option>)}</select></label>
      <label className="field">Periodo<select required value={form.periodoId} onChange={e => setForm({ ...form, periodoId: e.target.value })}><option value="">Seleccionar</option>{periodos.map(p => <option key={p.periodoId} value={p.periodoId}>{p.anio}-{p.numeroPeriodo}</option>)}</select></label>
      <label className="field">Horario (HH:mm-HH:mm)<input required placeholder="08:00-10:00" value={form.horario} onChange={e => setForm({ ...form, horario: e.target.value })}/></label>
      <label className="field">Cupo<input type="number" min="1" required value={form.cupo} onChange={e => setForm({ ...form, cupo: e.target.value })}/></label>
    </form></Modal>}
    {modal === 'eliminar' && <Modal titulo="Confirmar eliminación" error={error} onClose={() => setModal('')} actions={<><button className="btn btn-soft" onClick={() => setModal('')}>Cancelar</button><button className="btn btn-danger" onClick={eliminar}>Eliminar</button></>}><p>¿Deseas eliminar el grupo {form.numeroGrupo} de {nombreCurso(form.cursoId)}? No se puede eliminar si tiene matrículas asociadas.</p></Modal>}
  </section>;
}
