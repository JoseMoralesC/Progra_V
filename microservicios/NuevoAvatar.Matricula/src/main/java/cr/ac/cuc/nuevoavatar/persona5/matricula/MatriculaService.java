package cr.ac.cuc.nuevoavatar.persona5.matricula;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.Objects;
import java.util.function.Function;
import java.util.stream.Collectors;

import cr.ac.cuc.nuevoavatar.persona5.academico.Curso;
import cr.ac.cuc.nuevoavatar.persona5.academico.CursoRepository;
import cr.ac.cuc.nuevoavatar.persona5.academico.Grupo;
import cr.ac.cuc.nuevoavatar.persona5.academico.GrupoRepository;
import cr.ac.cuc.nuevoavatar.persona5.academico.Periodo;
import cr.ac.cuc.nuevoavatar.persona5.academico.PeriodoRepository;
import cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable;
import cr.ac.cuc.nuevoavatar.integracion.DatosRemotos;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SeguridadClient;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SesionActualRemota;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class MatriculaService {

    private final MatriculaRepository matriculas;
    private final CursoRepository cursos;
    private final GrupoRepository grupos;
    private final PeriodoRepository periodos;
    private final cr.ac.cuc.nuevoavatar.integracion.DatosRemotos datos;
    private final SeguridadClient seguridad;

    public MatriculaService(
            MatriculaRepository matriculas,
            CursoRepository cursos,
            GrupoRepository grupos,
            PeriodoRepository periodos, cr.ac.cuc.nuevoavatar.integracion.DatosRemotos datos,
            SeguridadClient seguridad) {
        this.matriculas = matriculas;
        this.cursos = cursos;
        this.grupos = grupos;
        this.periodos = periodos;
        this.datos = datos;
        this.seguridad = seguridad;
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public MatriculaResponse crear(MatriculaRequest request) {
        return crearValidada(request, "administrativa");
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public MatriculaResponse crearPropia(String bearerToken, MatriculaPropiaRequest request) {
        String identificacion = identidadEstudiante(bearerToken);
        if (!cursos.existsById(request.cursoId())) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "El curso seleccionado no existe");
        }
        Grupo grupo = grupos.findById(request.grupoId()).orElseThrow(() ->
            new ResponseStatusException(HttpStatus.NOT_FOUND, "El grupo seleccionado no existe")
        );
        if (!grupo.getCursoId().equals(request.cursoId())) {
            throw invalido("El grupo no pertenece al curso indicado");
        }
        if (!periodos.existsById(grupo.getPeriodoId())) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "El periodo del grupo no existe");
        }
        MatriculaRequest interna = new MatriculaRequest(
            identificacion, request.cursoId(), request.grupoId(), grupo.getPeriodoId());
        MatriculaResponse creada = crearValidada(interna, "propia");
        AuditoriaFiable.registrarMovimientoHttp("Creación de matrícula propia");
        return creada;
    }

    private MatriculaResponse crearValidada(MatriculaRequest request, String origen) {
        validar(request, null, null);
        Matricula matricula = new Matricula();
        matricula.setFechaMatricula(LocalDateTime.now());
        asignar(matricula, request);
        var actual = MatriculaResponse.desde(guardarSinDuplicado(matricula));
        if ("administrativa".equals(origen)) {
            AuditoriaFiable.registrarMovimientoHttp("Creación de matricula: " + actual);
        }
        return actual;
    }

    @Transactional(isolation = Isolation.SERIALIZABLE)
    public MatriculaResponse modificar(Integer id, MatriculaRequest request) {
        Matricula matricula = buscarO404(id);
        var anterior = MatriculaResponse.desde(matricula);
        validar(request, id, matricula);
        asignar(matricula, request);
        var actual = MatriculaResponse.desde(guardarSinDuplicado(matricula));
        cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable.registrarMovimientoHttp("Modificación de matricula. Anterior: " + anterior + " Actual: " + actual);
        return actual;
    }

    @Transactional
    public void eliminar(Integer id) {
        Matricula matricula = buscarO404(id);
        var anterior = MatriculaResponse.desde(matricula);
        matricula.setEstado(Matricula.ANULADA);
        matriculas.saveAndFlush(matricula);
        cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable.registrarMovimientoHttp("Modificación de matricula. Motivo: Anulación. Anterior: " + anterior + " Actual: " + MatriculaResponse.desde(matricula));
    }

    @Transactional(readOnly = true)
    public List<MatriculaResponse> listarPorCursoYGrupo(
            Integer cursoId,
            Integer grupoId) {
        return matriculas.findByCursoIdAndGrupoIdAndEstado(
                cursoId,
                grupoId,
                Matricula.ACTIVA
            )
            .stream()
            .map(MatriculaResponse::desde)
            .toList();
    }

    @Transactional(readOnly = true)
    public List<MatriculaResponse> listarPropias(String token, String usuario, boolean periodoActual) {
        var sesion = seguridad.obtenerSesion(token);
        if (sesion.usuarioId() == null || !sesion.usuarioId().equalsIgnoreCase(usuario)) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "La identidad de sesión no coincide con el token");
        }
        String identificacion = identidadEstudiante(sesion);
        var catalogoPeriodos = periodos.filtrar(Map.of());
        var periodosPorId = catalogoPeriodos.stream().collect(Collectors.toMap(Periodo::getId, Function.identity()));
        LocalDate hoy = LocalDate.now();
        Set<Integer> periodosVigentes = periodoActual
                ? catalogoPeriodos.stream().filter(this::periodoActivo)
                        .map(Periodo::getId).collect(Collectors.toSet())
                : Set.of();
        if (periodoActual && periodosVigentes.isEmpty()) return List.of();
        var registros = periodoActual
                ? matriculas.findByIdentificacionEstudianteAndEstadoOrderByPeriodoIdDescFechaMatriculaDesc(
                    identificacion, Matricula.ACTIVA)
                : matriculas.findByIdentificacionEstudianteOrderByFechaMatriculaDesc(identificacion);
        return registros.stream()
                .filter(matricula -> !periodoActual || periodosVigentes.contains(matricula.getPeriodoId()))
                .map(matricula -> {
                    var curso = datos.buscar("Curso", "Curso", "CursoId", matricula.getCursoId()).orElse(java.util.Map.of());
                    var grupo = datos.buscar("Grupo", "Grupo", "GrupoId", matricula.getGrupoId()).orElse(java.util.Map.of());
                    String nombre = DatosRemotos.texto(curso, "Nombre");
                    Integer numero = DatosRemotos.valor(grupo, "NumeroGrupo") instanceof Number n ? n.intValue() : null;
                    String horario = DatosRemotos.texto(grupo, "Horario");
                    String profesor = DatosRemotos.valor(grupo, "ProfesorId") instanceof Number id
                            ? datos.buscar("Profesor", "Profesor", "ProfesorId", id.intValue())
                                    .map(fila -> DatosRemotos.texto(fila, "NombreCompleto"))
                                    .orElse(null)
                            : null;
                    var periodo = periodosPorId.get(matricula.getPeriodoId());
                    return MatriculaResponse.desde(matricula, nombre, numero, horario, profesor,
                            periodo == null ? null : periodo.getAnio(),
                            periodo == null ? null : periodo.getNumeroPeriodo(),
                            periodo == null || periodo.getFechaFin() == null ? null : hoy.isAfter(periodo.getFechaFin()));
                }).toList();
    }

    @Transactional(readOnly = true)
    public List<MatriculaOpcionResponse> opcionesPropias(String bearerToken) {
        identidadEstudiante(bearerToken);
        Map<Integer, Curso> cursosPorId = cursos.filtrar(Map.of()).stream()
            .filter(c -> c.getId() != null && c.getNombre() != null && !c.getNombre().isBlank())
            .collect(Collectors.toMap(Curso::getId, Function.identity(), (primero, ignorado) -> primero));
        Map<Integer, Periodo> periodosPorId = periodos.filtrar(Map.of()).stream()
            .filter(p -> p.getId() != null && p.getFechaInicio() != null && p.getFechaFin() != null)
            .collect(Collectors.toMap(Periodo::getId, Function.identity(), (primero, ignorado) -> primero));
        Map<Integer, String> profesoresPorId = new HashMap<>();
        for (Map<String, Object> profesor : datos.listar("Profesor", "Profesor", Map.of())) {
            Integer id = enteroOpcional(DatosRemotos.valor(profesor, "ProfesorId"));
            String nombre = textoOpcional(DatosRemotos.valor(profesor, "NombreCompleto"));
            if (id != null && nombre != null && !nombre.isBlank()) profesoresPorId.putIfAbsent(id, nombre.trim());
        }

        List<MatriculaOpcionResponse> opciones = new ArrayList<>();
        for (Grupo grupo : grupos.filtrar(Map.of())) {
            if (grupo.getId() == null || grupo.getCursoId() == null || grupo.getPeriodoId() == null
                    || grupo.getNumeroGrupo() == null || grupo.getProfesorId() == null
                    || grupo.getHorario() == null || grupo.getCupo() == null) continue;
            Curso curso = cursosPorId.get(grupo.getCursoId());
            Periodo periodo = periodosPorId.get(grupo.getPeriodoId());
            String profesor = profesoresPorId.get(grupo.getProfesorId());
            if (curso == null || periodo == null || profesor == null || !periodoActivo(periodo)) continue;
            opciones.add(new MatriculaOpcionResponse(
                curso.getId(), curso.getNombre().trim(), grupo.getId(), grupo.getNumeroGrupo(),
                periodo.getId(), periodo.getAnio(), periodo.getNumeroPeriodo(),
                periodo.getFechaInicio(), periodo.getFechaFin(), profesor,
                grupo.getHorario().trim(), grupo.getCupo()));
        }
        return opciones;
    }

    private String identidadEstudiante(String bearerToken) {
        return identidadEstudiante(seguridad.obtenerSesion(bearerToken));
    }

    private String identidadEstudiante(SesionActualRemota sesion) {
        if (sesion.usuarioId() == null || sesion.usuarioId().isBlank()) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                "Autenticación devolvió una sesión incompleta");
        }
        if (!"ESTUDIANTE".equalsIgnoreCase(sesion.rol())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "La operación requiere una sesión de estudiante");
        }
        String identificacion = sesion.identificacion() == null ? "" : sesion.identificacion().trim();
        String estudianteId = sesion.estudianteId() == null ? "" : sesion.estudianteId().trim();
        if (identificacion.isBlank() || estudianteId.isBlank() || !identificacion.equals(estudianteId)) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN,
                "La sesión no tiene un vínculo único con un expediente de estudiante");
        }
        return estudianteId;
    }

    private Matricula buscarO404(Integer id) {
        return matriculas.findById(id).orElseThrow(() ->
            new ResponseStatusException(HttpStatus.NOT_FOUND, "Matricula no encontrada")
        );
    }

    private void validar(MatriculaRequest request, Integer idActual, Matricula actual) {
        datos.exigir("Expediente","Estudiante","Identificacion",request.identificacionEstudiante().trim());
        if (!cursos.existsById(request.cursoId())) {
            throw invalido("El curso no existe");
        }

        Grupo grupo = grupos.findById(request.grupoId()).orElseThrow(() ->
            invalido("El grupo no existe")
        );
        if (!grupo.getCursoId().equals(request.cursoId())) {
            throw invalido("El grupo no pertenece al curso indicado");
        }
        if (!grupo.getPeriodoId().equals(request.periodoId())) {
            throw invalido("El grupo no pertenece al periodo indicado");
        }

        Periodo periodo = periodos.findById(request.periodoId()).orElseThrow(() ->
            invalido("El periodo no existe")
        );
        if (!periodoActivo(periodo)) {
            throw invalido("El periodo no esta activo");
        }

        long ocupacion = matriculas.contarActivasGrupoBloqueando(
            request.cursoId(), request.grupoId(), request.periodoId());
        boolean actualOcupaDestino = actual != null
            && Matricula.ACTIVA.equals(actual.getEstado())
            && actual.getCursoId().equals(request.cursoId())
            && actual.getGrupoId().equals(request.grupoId())
            && actual.getPeriodoId().equals(request.periodoId());
        boolean duplicada = matriculas
            .findFirstByIdentificacionEstudianteAndCursoIdAndGrupoIdAndPeriodoIdAndEstado(
                request.identificacionEstudiante().trim(),
                request.cursoId(),
                request.grupoId(),
                request.periodoId(),
                Matricula.ACTIVA
            )
            .filter(matricula -> !matricula.getId().equals(idActual))
            .isPresent();
        if (duplicada) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "El estudiante ya tiene una matricula activa para ese curso y grupo"
            );
        }
        Integer cupo = grupo.getCupo();
        if (cupo == null || cupo <= 0) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                "El servicio Grupo no proporcionó un cupo válido");
        }
        if (ocupacion - (actualOcupaDestino ? 1 : 0) >= cupo) {
            throw new ResponseStatusException(HttpStatus.CONFLICT,
                "El grupo alcanzó su cupo máximo");
        }
    }

    /**
     * La fecha de referencia es LocalDate.now() en la zona local de la JVM.
     * Los límites FechaInicio y FechaFin son inclusivos; Periodo no aporta otro estado.
     */
    private boolean periodoActivo(Periodo periodo) {
        LocalDate hoy = LocalDate.now();
        return !hoy.isBefore(periodo.getFechaInicio())
            && !hoy.isAfter(periodo.getFechaFin());
    }

    private ResponseStatusException invalido(String mensaje) {
        return new ResponseStatusException(HttpStatus.UNPROCESSABLE_CONTENT, mensaje);
    }

    private void asignar(Matricula matricula, MatriculaRequest request) {
        matricula.setIdentificacionEstudiante(
            request.identificacionEstudiante().trim()
        );
        matricula.setCursoId(request.cursoId());
        matricula.setGrupoId(request.grupoId());
        matricula.setPeriodoId(request.periodoId());
        matricula.setEstado(Matricula.ACTIVA);
    }

    private Matricula guardarSinDuplicado(Matricula matricula) {
        try {
            return matriculas.saveAndFlush(matricula);
        } catch (DataIntegrityViolationException ex) {
            if (contieneNombreIndice(ex, "UX_Matricula_Activa")) {
                throw new ResponseStatusException(HttpStatus.CONFLICT,
                    "El estudiante ya tiene una matrícula activa para ese curso y grupo", ex);
            }
            throw ex;
        }
    }

    private boolean contieneNombreIndice(Throwable error, String indice) {
        for (Throwable actual = error; actual != null; actual = actual.getCause()) {
            if (actual.getMessage() != null && actual.getMessage().contains(indice)) return true;
        }
        return false;
    }

    private static Integer enteroOpcional(Object valor) {
        if (valor instanceof Number numero) return numero.intValue();
        if (valor == null) return null;
        try { return Integer.valueOf(valor.toString()); }
        catch (NumberFormatException ex) { return null; }
    }

    private static String textoOpcional(Object valor) {
        return valor == null ? null : Objects.toString(valor);
    }
}

