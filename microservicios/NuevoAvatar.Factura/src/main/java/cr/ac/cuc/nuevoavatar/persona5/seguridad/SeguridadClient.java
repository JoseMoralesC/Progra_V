package cr.ac.cuc.nuevoavatar.persona5.seguridad;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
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
        this.cliente = RestClient.builder().baseUrl(baseUrl).build();
    }

    public boolean validar(String bearerToken) {
        try {
            Boolean respuesta = cliente.get()
                .uri("/validate")
                .header(HttpHeaders.AUTHORIZATION, bearerToken)
                .retrieve()
                .body(Boolean.class);
            return Boolean.TRUE.equals(respuesta);
        } catch (RestClientException ex) {
            LOG.warn("No fue posible validar el token con Seguridad: {}", ex.getMessage());
            return false;
        }
    }

    public SesionActual obtenerSesion(String bearerToken) {
        try {
            SesionActual sesion = cliente.get()
                .uri("/sesion")
                .header(HttpHeaders.AUTHORIZATION, bearerToken)
                .retrieve()
                .body(SesionActual.class);
            if (sesion == null || sesion.usuarioID() == null || sesion.rol() == null) {
                throw new ResponseStatusException(
                    HttpStatus.SERVICE_UNAVAILABLE,
                    "Identidad de sesión no disponible"
                );
            }
            return sesion;
        } catch (RestClientResponseException ex) {
            if (ex.getStatusCode().value() == 401) {
                throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "No autorizado", ex);
            }
            if (ex.getStatusCode().value() == 403) {
                throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Cuenta sin acceso autorizado", ex);
            }
            throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "No fue posible consultar la sesión",
                ex
            );
        } catch (RestClientException ex) {
            throw new ResponseStatusException(
                HttpStatus.SERVICE_UNAVAILABLE,
                "No fue posible consultar la sesión",
                ex
            );
        }
    }

    public void registrarBitacora(
            String bearerToken,
            String usuario,
            String descripcion) {
        auditoria.registrar(usuario, descripcion);
    }

    public record SesionActual(String usuarioID, String nombre, String rol,
            String tipoIdentificacion, String identificacion, String estudianteId,
            Integer profesorId) {
    }
}

