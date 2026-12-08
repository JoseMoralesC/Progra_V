package cr.ac.cuc.nuevoavatar.persona5.pago;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

import cr.ac.cuc.nuevoavatar.persona5.factura.Factura;
import cr.ac.cuc.nuevoavatar.persona5.factura.FacturaRepository;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SeguridadClient;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.web.server.ResponseStatusException;

class Web8PagoServiceTest {

    private PagoRepository pagos;
    private FacturaRepository facturas;
    private OperacionPagoService operaciones;
    private PagoService servicio;

    @BeforeEach
    void preparar() {
        pagos = mock(PagoRepository.class);
        facturas = mock(FacturaRepository.class);
        operaciones = mock(OperacionPagoService.class);
        SeguridadClient seguridad = mock(SeguridadClient.class);
        servicio = new PagoService(
            pagos, facturas, operaciones, seguridad,
            mock(PlatformTransactionManager.class)
        );
        when(seguridad.obtenerSesion("Bearer token")).thenReturn(new SeguridadClient.SesionActual(
            "estudiante@cuc.cr", "Estudiante", "ESTUDIANTE", "CEDULA",
            "111111111", "111111111", null
        ));
    }

    @Test
    void reintentoConMontoDistintoNoCompletaElPagoPendiente() {
        Pago aplicado = pago(10, 2, Pago.APLICADO, null);
        when(pagos.findById(10)).thenReturn(Optional.of(aplicado));
        when(operaciones.pendiente(2)).thenReturn(Optional.of(new OperacionPagoService.Operacion(
            "operacion-pago", 10, 2, "PAGO", "PENDIENTE", "PAGADA", "PENDIENTE"
        )));
        assertThatThrownBy(() -> servicio.crear(new CrearPagoRequest(2, BigDecimal.ONE)))
            .isInstanceOf(ResponseStatusException.class)
            .hasMessageContaining("El monto debe cancelar el total");
        org.mockito.Mockito.verify(operaciones, org.mockito.Mockito.never())
            .exigirCompletada(org.mockito.ArgumentMatchers.any());
    }

    @Test
    void facturaPendienteSinPagoNoInventaRegistros() {
        Factura factura = facturaPropia(Factura.PENDIENTE);
        when(facturas.findById(1)).thenReturn(Optional.of(factura));
        when(pagos.findByFacturaIdOrderByFechaPagoDesc(1)).thenReturn(List.of());

        assertThat(servicio.listarPropios(1, "Bearer token", "estudiante@cuc.cr"))
            .isEmpty();
    }

    @Test
    void facturaPagadaMuestraElPagoAplicado() {
        Pago aplicado = pago(10, 2, Pago.APLICADO, null);
        Factura factura = facturaPropia(Factura.PAGADA);
        when(facturas.findById(2)).thenReturn(Optional.of(factura));
        when(pagos.findByFacturaIdOrderByFechaPagoDesc(2)).thenReturn(List.of(aplicado));

        List<PagoPropioResponse> resultado = servicio.listarPropios(
            2, "Bearer token", "estudiante@cuc.cr"
        );

        assertThat(resultado).singleElement().satisfies(respuesta -> {
            assertThat(respuesta.estado()).isEqualTo(Pago.APLICADO);
            assertThat(respuesta.estadoConciliacion()).isEqualTo("SINCRONIZADO");
            assertThat(respuesta.tipoOperacionPendiente()).isNull();
        });
    }

    @Test
    void pagoReversadoSeMantieneAnuladoYSeparadoDeLaConciliacion() {
        Pago anulado = pago(11, 3, Pago.ANULADO, "Solicitud del estudiante");
        Pago anuladoAnterior = pago(12, 3, Pago.ANULADO, "Reverso anterior");
        Factura factura = facturaPropia(Factura.PENDIENTE);
        when(facturas.findById(3)).thenReturn(Optional.of(factura));
        when(pagos.findByFacturaIdOrderByFechaPagoDesc(3)).thenReturn(List.of(anulado, anuladoAnterior));
        when(operaciones.pendiente(3)).thenReturn(Optional.of(new OperacionPagoService.Operacion(
            "operacion-reverso", 11, 3, "REVERSO", "PAGADA", "PENDIENTE", "PENDIENTE"
        )));

        List<PagoPropioResponse> resultado = servicio.listarPropios(
            3, "Bearer token", "estudiante@cuc.cr"
        );

        assertThat(resultado).filteredOn(respuesta -> respuesta.id() == 11).singleElement().satisfies(respuesta -> {
            assertThat(respuesta.estado()).isEqualTo(Pago.ANULADO);
            assertThat(respuesta.motivoReversion()).isEqualTo("Solicitud del estudiante");
            assertThat(respuesta.estadoConciliacion()).isEqualTo("RECUPERACION_PENDIENTE");
            assertThat(respuesta.tipoOperacionPendiente()).isEqualTo("REVERSO");
        });
        assertThat(resultado).filteredOn(respuesta -> respuesta.id() == 12).singleElement()
            .satisfies(respuesta -> {
                assertThat(respuesta.estadoConciliacion()).isEqualTo("SINCRONIZADO");
                assertThat(respuesta.tipoOperacionPendiente()).isNull();
            });
    }

    @Test
    void unPagoDeOtraPersonaRespondeComoNoEncontrado() {
        Pago ajeno = pago(50, 9, Pago.APLICADO, null);
        Factura facturaAjena = mock(Factura.class);
        when(facturaAjena.getIdentificacionEstudiante()).thenReturn("222222222");
        when(pagos.findById(50)).thenReturn(Optional.of(ajeno));
        when(facturas.findById(9)).thenReturn(Optional.of(facturaAjena));

        assertThatThrownBy(() -> servicio.obtenerPropio(
            50, "Bearer token", "estudiante@cuc.cr"
        )).isInstanceOfSatisfying(ResponseStatusException.class,
            error -> assertThat(error.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND));
    }

    private Factura facturaPropia(String estado) {
        Factura factura = mock(Factura.class);
        when(factura.getIdentificacionEstudiante()).thenReturn("111111111");
        when(factura.getEstado()).thenReturn(estado);
        return factura;
    }

    private Pago pago(int id, int facturaId, String estado, String motivo) {
        Pago pago = mock(Pago.class);
        when(pago.getId()).thenReturn(id);
        when(pago.getFacturaId()).thenReturn(facturaId);
        when(pago.getPeriodoId()).thenReturn(20);
        when(pago.getMonto()).thenReturn(new BigDecimal("30600.00"));
        when(pago.getEstado()).thenReturn(estado);
        when(pago.getMotivoReversion()).thenReturn(motivo);
        return pago;
    }
}
