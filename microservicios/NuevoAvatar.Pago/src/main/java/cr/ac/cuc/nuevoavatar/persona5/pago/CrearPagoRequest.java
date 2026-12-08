package cr.ac.cuc.nuevoavatar.persona5.pago;

import java.math.BigDecimal;

import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;

public record CrearPagoRequest(
    @NotNull @Positive Integer facturaId,
    @Positive @Digits(integer = 10, fraction = 2) BigDecimal monto
) {
}

