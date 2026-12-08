package cr.ac.cuc.nuevoavatar.persona5.seguridad;

import com.fasterxml.jackson.annotation.JsonProperty;

/** Respuesta mínima del contrato GET /sesion de Autenticación. */
public record SesionActualRemota(
    @JsonProperty("usuarioID") String usuarioId,
    @JsonProperty("nombre") String nombre,
    @JsonProperty("rol") String rol,
    @JsonProperty("identificacion") String identificacion,
    @JsonProperty("estudianteId") String estudianteId
) {
}
