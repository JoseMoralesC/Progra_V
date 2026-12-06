package cr.ac.cuc.nuevoavatar.persona4.prematricula;

import static cr.ac.cuc.nuevoavatar.persona4.seguridad.AutorizacionInterceptor.TOKEN_ATTRIBUTE;
import static cr.ac.cuc.nuevoavatar.persona4.seguridad.AutorizacionInterceptor.USER_ATTRIBUTE;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.client.RestClient;

class ConfirmacionPrematriculaTest {
    private final ObjectMapper json = new ObjectMapper();
    private final String usuario = "estudiante@example.test";
    private HttpServer ipn3;
    private MockMvc mvc;
    private volatile JsonNode correo;
    private int estadoIpn3 = 200;

    @BeforeEach
    void preparar() throws Exception {
        ipn3 = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        ipn3.createContext("/notificar", peticion -> {
            try (peticion) {
                correo = json.readTree(peticion.getRequestBody());
                byte[] respuesta = "{\"estado\":\"ENVIADA\"}".getBytes(StandardCharsets.UTF_8);
                peticion.getResponseHeaders().add("Content-Type", "application/json");
                peticion.sendResponseHeaders(estadoIpn3, respuesta.length);
                peticion.getResponseBody().write(respuesta);
            }
        });
        ipn3.start();
        var servicio = mock(PrematriculaService.class);
        when(servicio.crearPropia(any(), eq("Bearer prueba"), eq(usuario))).thenReturn(
                new PrematriculaResponse(25, "101230456", 1, List.of(5), null, 2));
        var notificaciones = new CorreoPrematricula(RestClient.builder(),
                "http://127.0.0.1:" + ipn3.getAddress().getPort(), 2000, 2000);
        mvc = MockMvcBuilders.standaloneSetup(new PrematriculaController(servicio, json, notificaciones)).build();
    }

    @AfterEach
    void cerrar() {
        ipn3.stop(0);
    }

    private MockHttpServletRequestBuilder solicitud() {
        return post("/prematricula/propio")
                .requestAttr(TOKEN_ATTRIBUTE, "Bearer prueba").requestAttr(USER_ATTRIBUTE, usuario)
                .contentType(MediaType.APPLICATION_JSON)
                .content("{\"carreraId\":1,\"cursos\":[5],\"periodoId\":2}");
    }

    @Test
    void registroSinNotificacionConservaElContratoWeb() throws Exception {
        mvc.perform(solicitud()).andExpect(status().isCreated())
                .andExpect(header().doesNotExist("X-Notificacion")).andExpect(jsonPath("$.id").value(25));
        assertThat(correo).isNull();
    }

    @Test
    void notificaSoloAlUsuarioDeLaSesion() throws Exception {
        mvc.perform(solicitud().param("notificar", "true")).andExpect(status().isCreated())
                .andExpect(header().string("X-Notificacion", "ENVIADA"));
        assertThat(correo.get("email").asText()).isEqualTo(usuario);
        assertThat(correo.get("cuerpoHtml").asText()).contains("25");
    }

    @Test
    void unFalloDelCorreoConservaLaPrematriculaCreada() throws Exception {
        estadoIpn3 = 502;
        mvc.perform(solicitud().param("notificar", "true")).andExpect(status().isCreated())
                .andExpect(header().string("X-Notificacion", "NO_CONFIRMADA")).andExpect(jsonPath("$.id").value(25));
    }
}
