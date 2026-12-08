package cr.ac.cuc.nuevoavatar.persona5.pago;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ReversarPagoRequest(
    @NotBlank @Size(max = 500) String motivo
) {
}
