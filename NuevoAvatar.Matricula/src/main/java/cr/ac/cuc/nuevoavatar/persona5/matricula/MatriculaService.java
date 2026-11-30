package cr.ac.cuc.nuevoavatar.persona5.matricula;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.stream.Collectors;

import cr.ac.cuc.nuevoavatar.persona5.academico.CursoRepository;
import cr.ac.cuc.nuevoavatar.persona5.academico.Grupo;
import cr.ac.cuc.nuevoavatar.persona5.academico.GrupoRepository;
import cr.ac.cuc.nuevoavatar.persona5.academico.Periodo;
import cr.ac.cuc.nuevoavatar.persona5.academico.PeriodoRepository;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SeguridadClient;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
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
            PeriodoRepository periodos, cr.ac.cuc.nuevoavatar.integracion.DatosRemotos datos, SeguridadClient seguridad) {
        this.matriculas = matriculas;
        this.cursos = cursos;
        this.grupos = grupos;
        this.periodos = periodos;
        this.datos = datos;
        this.seguridad = seguridad;
    }

    @Transactional
    public MatriculaResponse crear(MatriculaRequest request) {
        validar(request, null);
        Matricula matricula = new Matricula();
        matricula.setFechaMatricula(LocalDateTime.now());
        asignar(matricula, request);
        var actual = MatriculaResponse.desde(matriculas.saveAndFlush(matricula));
        cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable.registrarMovimientoHttp("Creación de matricula: " + actual);
        return actual;
    }

    @Transactional
    public MatriculaResponse modificar(Integer id, MatriculaRequest request) {
        Matricula matricula = buscarO404(id);
        var anterior = MatriculaResponse.desde(matricula);
        validar(request, id);
        asignar(matricula, request);
        var actual = MatriculaResponse.desde(matriculas.saveAndFlush(matricula));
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
        if (!sesion.usuarioID().equalsIgnoreCase(usuario)) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "La identidad de sesión no coincide con el token");
        }
        if (!"ESTUDIANTE".equalsIgnoreCase(sesion.rol()) || sesion.identificacion() == null || sesion.identificacion().isBlank()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "La operación requiere el rol ESTUDIANTE");
        }
        Set<Integer> periodosVigentes = periodoActual
                ? periodos.filtrar(Map.of()).stream().filter(this::periodoActivo)
                        .map(Periodo::getId).collect(Collectors.toSet())
                : Set.of();
        if (periodoActual && periodosVigentes.isEmpty()) return List.of();
        return matriculas.findByIdentificacionEstudianteAndEstadoOrderByPeriodoIdDescFechaMatriculaDesc(
                sesion.identificacion().trim(), Matricula.ACTIVA).stream()
                .filter(matricula -> !periodoActual || periodosVigentes.contains(matricula.getPeriodoId()))
                .map(matricula -> {
                    var curso = datos.buscar("Curso", "Curso", "CursoId", matricula.getCursoId()).orElse(java.util.Map.of());
                    var grupo = datos.buscar("Grupo", "Grupo", "GrupoId", matricula.getGrupoId()).orElse(java.util.Map.of());
                    String nombre = cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.texto(curso, "Nombre");
                    Integer numero = cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.valor(grupo, "NumeroGrupo") instanceof Number n ? n.intValue() : null;
                    String horario = cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.texto(grupo, "Horario");
                    String profesor = cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.valor(grupo, "ProfesorId") instanceof Number id
                            ? datos.buscar("Profesor", "Profesor", "ProfesorId", id.intValue())
                                    .map(fila -> cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.texto(fila, "NombreCompleto"))
                                    .orElse(null)
                            : null;
                    return MatriculaResponse.desde(matricula, nombre, numero, horario, profesor);
                }).toList();
    }

    private Matricula buscarO404(Integer id) {
        return matriculas.findById(id).orElseThrow(() ->
            new ResponseStatusException(HttpStatus.NOT_FOUND, "Matricula no encontrada")
        );
    }

    private void validar(MatriculaRequest request, Integer idActual) {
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
    }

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
}

