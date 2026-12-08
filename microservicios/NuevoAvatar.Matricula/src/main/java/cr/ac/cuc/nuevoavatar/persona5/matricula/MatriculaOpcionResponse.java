package cr.ac.cuc.nuevoavatar.persona5.matricula;

import java.time.LocalDate;

/**
 * Opción pública mínima de WEB5. Solo se emiten grupos cuyo período está activo
 * según la regla inclusiva de fechas y el reloj local del servicio.
 */
public record MatriculaOpcionResponse(
    Integer cursoId,
    String cursoNombre,
    Integer grupoId,
    Integer numeroGrupo,
    Integer periodoId,
    Integer anio,
    Integer numeroPeriodo,
    LocalDate fechaInicio,
    LocalDate fechaFin,
    String profesorNombre,
    String horario,
    Integer cupo
) {
}
