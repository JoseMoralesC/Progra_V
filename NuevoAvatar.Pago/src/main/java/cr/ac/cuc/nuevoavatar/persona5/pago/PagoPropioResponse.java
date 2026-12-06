package cr.ac.cuc.nuevoavatar.persona5.pago;

import java.math.BigDecimal;
import java.time.LocalDateTime;

public record PagoPropioResponse(
    Integer id,
    Integer facturaId,
    Integer periodoId,
    BigDecimal monto,
    String estado,
    LocalDateTime fechaPago,
    String motivoReversion,
    String estadoConciliacion,
    String tipoOperacionPendiente
) {
    public static PagoPropioResponse desde(Pago pago, String tipoOperacionPendiente) {
        return new PagoPropioResponse(
            pago.getId(), pago.getFacturaId(), pago.getPeriodoId(), pago.getMonto(),
            pago.getEstado(), pago.getFechaPago(), pago.getMotivoReversion(),
            tipoOperacionPendiente == null ? "SINCRONIZADO" : "RECUPERACION_PENDIENTE",
            tipoOperacionPendiente
        );
    }
}
