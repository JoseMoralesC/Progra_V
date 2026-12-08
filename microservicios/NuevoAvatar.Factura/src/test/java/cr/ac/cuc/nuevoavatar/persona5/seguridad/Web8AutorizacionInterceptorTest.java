package cr.ac.cuc.nuevoavatar.persona5.seguridad;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;

import java.nio.charset.StandardCharsets;
import java.util.Base64;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.HttpHeaders;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class Web8AutorizacionInterceptorTest {

    private static final String USUARIO = "estudiante@cuc.cr";
    private static final String TOKEN = token(USUARIO);
    private SeguridadClient seguridad;
    private AutorizacionInterceptor interceptor;

    @BeforeEach
    void preparar() {
        seguridad = mock(SeguridadClient.class);
        interceptor = new AutorizacionInterceptor(seguridad);
        when(seguridad.validar(TOKEN)).thenReturn(true);
        when(seguridad.obtenerSesion(TOKEN)).thenReturn(new SeguridadClient.SesionActual(
            USUARIO, "Estudiante", "ESTUDIANTE", "CEDULA", "111111111", "111111111", null
        ));
    }

    @Test
    void estudianteNoPuedeUsarRutasAdministrativasDeFactura() throws Exception {
        assertProhibida("POST", "/factura");
        assertProhibida("PUT", "/factura/1/reversar");
        assertProhibida("GET", "/factura/1");
    }

    @Test
    void estudiantePuedeContinuarHaciaSuConsultaPropia() throws Exception {
        MockHttpServletRequest request = solicitud("GET", "/factura/propio/1");
        MockHttpServletResponse response = new MockHttpServletResponse();

        assertThat(interceptor.preHandle(request, response, new Object())).isTrue();
        assertThat(request.getAttribute(AutorizacionInterceptor.USER_ATTRIBUTE)).isEqualTo(USUARIO);
    }

    @Test
    void administradorConservaAccesoALasRutasDeGestion() throws Exception {
        when(seguridad.obtenerSesion(TOKEN)).thenReturn(new SeguridadClient.SesionActual(
            USUARIO, "Administrador", "ADMINISTRADOR", "CEDULA", "111111111", null, null
        ));
        MockHttpServletResponse response = new MockHttpServletResponse();

        assertThat(interceptor.preHandle(solicitud("POST", "/factura"), response, new Object())).isTrue();
    }

    private void assertProhibida(String metodo, String ruta) throws Exception {
        MockHttpServletResponse response = new MockHttpServletResponse();
        assertThat(interceptor.preHandle(solicitud(metodo, ruta), response, new Object())).isFalse();
        assertThat(response.getStatus()).isEqualTo(403);
    }

    private MockHttpServletRequest solicitud(String metodo, String ruta) {
        MockHttpServletRequest request = new MockHttpServletRequest(metodo, ruta);
        request.addHeader(HttpHeaders.AUTHORIZATION, TOKEN);
        return request;
    }

    private static String token(String usuario) {
        String carga = Base64.getUrlEncoder().withoutPadding().encodeToString(
            ("{\"sub\":\"" + usuario + "\"}").getBytes(StandardCharsets.UTF_8)
        );
        return "Bearer e30." + carga + ".firma";
    }
}
