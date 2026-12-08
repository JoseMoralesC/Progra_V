package cr.ac.cuc.nuevoavatar.persona5.factura;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;

import cr.ac.cuc.nuevoavatar.persona5.matricula.MatriculaRepository;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SeguridadClient;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpStatus;
import org.springframework.web.server.ResponseStatusException;

class Web8FacturaServiceTest {

    private FacturaRepository facturas;
    private FacturaDetalleRepository detalles;
    private SeguridadClient seguridad;
    private FacturaService servicio;

    @BeforeEach
    void preparar() {
        facturas = mock(FacturaRepository.class);
        detalles = mock(FacturaDetalleRepository.class);
        seguridad = mock(SeguridadClient.class);
        servicio = new FacturaService(
            facturas,
            detalles,
            mock(MatriculaRepository.class),
            seguridad,
            mock(org.springframework.jdbc.core.JdbcTemplate.class)
        );
        when(seguridad.obtenerSesion("Bearer token")).thenReturn(new SeguridadClient.SesionActual(
            "estudiante@cuc.cr", "Estudiante", "ESTUDIANTE", "CEDULA",
            "111111111", "111111111", null
        ));
    }

    @Test
    void listaUnicamenteConLaIdentidadDerivadaDeLaSesion() {
        Factura pendiente = mock(Factura.class);
        when(pendiente.getId()).thenReturn(1);
        when(pendiente.getEstado()).thenReturn(Factura.PENDIENTE);
        when(facturas.filtrarPropias("111111111", 20, Factura.PENDIENTE))
            .thenReturn(List.of(pendiente));
        when(detalles.findByFacturaId(1)).thenReturn(List.of());

        List<FacturaResponse> resultado = servicio.listarPropias(
            20, "pendiente", "Bearer token", "estudiante@cuc.cr"
        );

        assertThat(resultado).hasSize(1);
        assertThat(resultado.getFirst().estado()).isEqualTo(Factura.PENDIENTE);
        verify(facturas).filtrarPropias("111111111", 20, Factura.PENDIENTE);
    }

    @Test
    void detallePropioConservaConceptosMontosYEstadoPersistidos() {
        Factura factura = mock(Factura.class);
        when(factura.getId()).thenReturn(7);
        when(factura.getSubtotal()).thenReturn(new BigDecimal("30000.00"));
        when(factura.getImpuesto()).thenReturn(new BigDecimal("600.00"));
        when(factura.getTotal()).thenReturn(new BigDecimal("30600.00"));
        when(factura.getEstado()).thenReturn(Factura.PAGADA);
        FacturaDetalle concepto = mock(FacturaDetalle.class);
        when(concepto.getId()).thenReturn(70);
        when(concepto.getDescripcion()).thenReturn("Servicios estudiantiles");
        when(concepto.getMonto()).thenReturn(new BigDecimal("30000.00"));
        when(facturas.findByIdAndIdentificacionEstudiante(7, "111111111"))
            .thenReturn(Optional.of(factura));
        when(detalles.findByFacturaId(7)).thenReturn(List.of(concepto));

        FacturaResponse resultado = servicio.obtenerPropia(
            7, "Bearer token", "estudiante@cuc.cr"
        );

        assertThat(resultado.subtotal()).isEqualByComparingTo("30000.00");
        assertThat(resultado.impuesto()).isEqualByComparingTo("600.00");
        assertThat(resultado.total()).isEqualByComparingTo("30600.00");
        assertThat(resultado.estado()).isEqualTo(Factura.PAGADA);
        assertThat(resultado.detalles()).singleElement().satisfies(detalle -> {
            assertThat(detalle.descripcion()).isEqualTo("Servicios estudiantiles");
            assertThat(detalle.monto()).isEqualByComparingTo("30000.00");
        });
    }

    @Test
    void unIdentificadorAjenoRespondeComoNoEncontrado() {
        when(facturas.findByIdAndIdentificacionEstudiante(99, "111111111"))
            .thenReturn(Optional.empty());

        assertThatThrownBy(() -> servicio.obtenerPropia(
            99, "Bearer token", "estudiante@cuc.cr"
        )).isInstanceOfSatisfying(ResponseStatusException.class,
            error -> assertThat(error.getStatusCode()).isEqualTo(HttpStatus.NOT_FOUND));
    }
}
