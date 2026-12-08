package cr.ac.cuc.nuevoavatar.persona5.matricula;

import java.time.LocalDateTime;

public record MatriculaResponse(
    Integer id,
    String identificacionEstudiante,
    Integer cursoId,
    Integer grupoId,
    Integer periodoId,
    String estado,
    LocalDateTime fechaMatricula,
    String cursoNombre,
    Integer numeroGrupo,
    String horario,
    String profesorNombre,
    Integer anio,
    Integer numeroPeriodo,
    Boolean periodoFinalizado
) {
    public static MatriculaResponse desde(Matricula matricula) {
        return new MatriculaResponse(
            matricula.getId(),
            matricula.getIdentificacionEstudiante(),
            matricula.getCursoId(),
            matricula.getGrupoId(),
            matricula.getPeriodoId(),
            matricula.getEstado(),
            matricula.getFechaMatricula(), null, null, null, null, null, null, null
        );
    }

    public static MatriculaResponse desde(Matricula matricula, String cursoNombre, Integer numeroGrupo,
            String horario, String profesorNombre, Integer anio, Integer numeroPeriodo, Boolean periodoFinalizado) {
        var base = desde(matricula);
        return new MatriculaResponse(base.id(), base.identificacionEstudiante(), base.cursoId(), base.grupoId(),
                base.periodoId(), base.estado(), base.fechaMatricula(), cursoNombre, numeroGrupo, horario,
                profesorNombre, anio, numeroPeriodo, periodoFinalizado);
    }
}

