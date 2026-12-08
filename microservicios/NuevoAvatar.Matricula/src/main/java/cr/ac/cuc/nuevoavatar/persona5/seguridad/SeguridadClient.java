package cr.ac.cuc.nuevoavatar.persona5.seguridad;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestClient;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestClientResponseException;
import org.springframework.web.server.ResponseStatusException;

@Component
public class SeguridadClient {
    @org.springframework.beans.factory.annotation.Autowired
    private cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable auditoria;

    private static final Logger LOG = LoggerFactory.getLogger(SeguridadClient.class);
    private final RestClient cliente;

    public SeguridadClient(@Value("${seguridad.service.url}") String baseUrl) {
        var factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(3000);
        factory.setReadTimeout(8000);
        this.cliente = RestClient.builder().baseUrl(baseUrl).requestFactory(factory).build();
    }

    public boolean validar(String bearerToken) {
        try {
            Boolean respuesta = cliente.get()
                .uri("/validate")
                .header(HttpHeaders.AUTHORIZATION, bearerToken)
                .retrieve()
                .body(Boolean.class);
            return Boolean.TRUE.equals(respuesta);
        } catch (RestClientResponseException ex) {
            if (ex.getStatusCode().value() == 401 || ex.getStatusCode().value() == 403) return false;
            LOG.warn("Autenticación rechazó la validación del token con HTTP {}", ex.getStatusCode().value());
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                "No fue posible validar la sesión con Autenticación", ex);
        } catch (RestClientException ex) {
            LOG.warn("No fue posible comunicarse con Autenticación para validar la sesión");
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                "Autenticación no está disponible", ex);
        }
    }

    public SesionActualRemota obtenerSesion(String bearerToken) {
        try {
            SesionActualRemota sesion = cliente.get().uri("/sesion")
                    .header(HttpHeaders.AUTHORIZATION, bearerToken)
                    .retrieve().body(SesionActualRemota.class);
            if (sesion == null || sesion.usuarioId() == null || sesion.rol() == null) {
                throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Identidad de sesión no disponible");
            }
            return sesion;
        } catch (RestClientResponseException ex) {
            if (ex.getStatusCode().value() == 401) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Sesión inválida o vencida", ex);
            }
            if (ex.getStatusCode().value() == 403) {
                throw new ResponseStatusException(HttpStatus.FORBIDDEN, "La cuenta no tiene una sesión autorizada", ex);
            }
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                "No fue posible consultar la sesión en Autenticación", ex);
        } catch (RestClientException ex) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE,
                "Autenticación no está disponible", ex);
        }
    }

    public void registrarBitacora(
            String bearerToken,
            String usuario,
            String descripcion) {
        auditoria.registrar(usuario, descripcion);
    }
}

