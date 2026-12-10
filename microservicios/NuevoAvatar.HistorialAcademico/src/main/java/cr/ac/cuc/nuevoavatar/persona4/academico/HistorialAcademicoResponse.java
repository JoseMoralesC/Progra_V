package cr.ac.cuc.nuevoavatar.persona4.academico;

import java.math.BigDecimal;

public record HistorialAcademicoResponse(Integer codigoCurso, String nombreCurso, BigDecimal promedio,
        Integer matriculaId, Integer periodoId, Integer anio, Integer numeroPeriodo) {}

