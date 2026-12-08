package cr.ac.cuc.nuevoavatar.persona5.factura;

import cr.ac.cuc.nuevoavatar.persona5.matricula.Matricula;

public record MatriculaFacturableResponse(
        Integer matriculaId,
        String identificacionEstudiante,
        Integer cursoId,
        Integer grupoId,
        Integer periodoId) {

    public static MatriculaFacturableResponse desde(Matricula matricula) {
        return new MatriculaFacturableResponse(
                matricula.getId(),
                matricula.getIdentificacionEstudiante(),
                matricula.getCursoId(),
                matricula.getGrupoId(),
                matricula.getPeriodoId());
    }
}
