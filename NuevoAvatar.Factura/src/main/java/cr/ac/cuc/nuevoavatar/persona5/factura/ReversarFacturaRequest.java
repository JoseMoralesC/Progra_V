package cr.ac.cuc.nuevoavatar.persona5.factura;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;

public record ReversarFacturaRequest(
        @NotBlank @Size(max = 500) String motivo) {
}
