package cr.ac.cuc.nuevoavatar.persona4.prematricula;

import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.stereotype.Component;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;

@Component
public class CorreoPrematricula {
    private final RestClient notificaciones;

    public CorreoPrematricula(RestClient.Builder builder,
            @Value("${NOTIFICACION_BASE_URL}") String url,
            @Value("${seguridad.connect-timeout-ms}") int conectar,
            @Value("${seguridad.read-timeout-ms}") int leer) {
        var factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(conectar);
        factory.setReadTimeout(leer);
        notificaciones = builder.baseUrl(url).requestFactory(factory).build();
    }

    public String confirmar(String token, String destinatario, int id) {
        try {
            var respuesta = notificaciones.post().uri("/notificar")
                    .header(HttpHeaders.AUTHORIZATION, token)
                    .body(Map.of("email", destinatario, "asunto", "Confirmación de prematrícula",
                            "cuerpoHtml", "<p>Se registró tu prematrícula número " + id + ".</p>"))
                    .retrieve().body(Resultado.class);
            if (respuesta != null && ("ENVIADA".equals(respuesta.estado())
                    || "ENVIADA_SIN_HISTORIAL".equals(respuesta.estado()))) {
                return "ENVIADA";
            }
        } catch (RestClientException ex) {
            // La prematrícula ya está confirmada aunque IPN3 no confirme el envío.
        }
        return "NO_CONFIRMADA";
    }

    private record Resultado(String estado) { }
}
