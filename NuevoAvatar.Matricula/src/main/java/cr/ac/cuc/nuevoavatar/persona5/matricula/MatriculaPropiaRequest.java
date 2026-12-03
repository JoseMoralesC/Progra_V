package cr.ac.cuc.nuevoavatar.persona5.matricula;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

/** La identidad y el periodo se resuelven en el servidor; el cliente solo elige curso y grupo. */
public record MatriculaPropiaRequest(
    @NotNull @Positive Integer cursoId,
    @NotNull @Positive Integer grupoId
) {
}
