package cr.ac.cuc.nuevoavatar.persona5.seguridad;

import static org.mockito.ArgumentMatchers.contains;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.verify;

import jakarta.servlet.http.HttpServletResponse;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;

class Web8BitacoraFilterTest {

    @Test
    void consultaPropiaDeFacturaSeEnviaALaBitacora() throws Exception {
        SeguridadClient seguridad = mock(SeguridadClient.class);
        MockHttpServletRequest request = new MockHttpServletRequest("GET", "/factura/propio");
        request.setAttribute(AutorizacionInterceptor.TOKEN_ATTRIBUTE, "Bearer token");
        request.setAttribute(AutorizacionInterceptor.USER_ATTRIBUTE, "estudiante@cuc.cr");
        MockHttpServletResponse response = new MockHttpServletResponse();

        new BitacoraFilter(seguridad).doFilter(request, response,
            (solicitud, respuesta) -> ((HttpServletResponse) respuesta).setStatus(200));

        verify(seguridad).registrarBitacora(
            eq("Bearer token"),
            eq("estudiante@cuc.cr"),
            contains("El usuario consulta /factura/propio. Estado HTTP: 200")
        );
    }
}
