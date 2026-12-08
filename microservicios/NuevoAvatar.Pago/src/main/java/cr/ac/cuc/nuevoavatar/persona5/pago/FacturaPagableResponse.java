package cr.ac.cuc.nuevoavatar.persona5.pago;

import java.math.BigDecimal;

import cr.ac.cuc.nuevoavatar.persona5.factura.Factura;

public record FacturaPagableResponse(
    Integer facturaId,
    String identificacionEstudiante,
    Integer periodoId,
    BigDecimal total,
    String estado
) {
    public static FacturaPagableResponse desde(Factura factura) {
        return new FacturaPagableResponse(
            factura.getId(),
            factura.getIdentificacionEstudiante(),
            factura.getPeriodoId(),
            factura.getTotal(),
            factura.getEstado()
        );
    }
}
