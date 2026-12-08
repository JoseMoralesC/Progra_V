package cr.ac.cuc.nuevoavatar.persona5.factura;

import java.net.URI;
import java.util.List;
import java.util.Map;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Positive;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RequestAttribute;
import org.springframework.web.bind.annotation.RestController;

import cr.ac.cuc.nuevoavatar.persona5.seguridad.AutorizacionInterceptor;

@Validated
@RestController
@RequestMapping("/factura")
public class FacturaController {

    private final FacturaService servicio;

    public FacturaController(FacturaService servicio) {
        this.servicio = servicio;
    }

    @PostMapping
    public ResponseEntity<FacturaResponse> crear(
            @Valid @RequestBody CrearFacturaRequest request) {
        FacturaResponse creada = servicio.crear(request);
        return ResponseEntity.created(URI.create("/factura/" + creada.id())).body(creada);
    }

    @PutMapping("/{id}/reversar")
    public FacturaResponse reversar(@PathVariable Integer id,
            @Valid @RequestBody ReversarFacturaRequest request) {
        return servicio.reversar(id, request);
    }

    @GetMapping("/{id}")
    public FacturaResponse obtener(@PathVariable Integer id) {
        return servicio.obtener(id);
    }

    @GetMapping("/opciones")
    public List<MatriculaFacturableResponse> listarMatriculasDisponibles() {
        return servicio.listarMatriculasDisponibles();
    }

    @GetMapping("/propio")
    public List<FacturaResponse> listarPropias(
            @RequestParam(required = false) @Positive Integer periodoId,
            @RequestParam(required = false) String estado,
            @RequestAttribute(AutorizacionInterceptor.TOKEN_ATTRIBUTE) String token,
            @RequestAttribute(AutorizacionInterceptor.USER_ATTRIBUTE) String usuario) {
        return servicio.listarPropias(periodoId, estado, token, usuario);
    }

    @GetMapping("/propio/{id}")
    public FacturaResponse obtenerPropia(
            @PathVariable @Positive Integer id,
            @RequestAttribute(AutorizacionInterceptor.TOKEN_ATTRIBUTE) String token,
            @RequestAttribute(AutorizacionInterceptor.USER_ATTRIBUTE) String usuario) {
        return servicio.obtenerPropia(id, token, usuario);
    }

    @GetMapping
    public List<FacturaResponse> listar(
            @RequestParam(required = false) @Positive Integer periodoId,
            @RequestParam(required = false) String estudiante,
            @RequestParam(required = false) String estado) {
        return servicio.listar(periodoId, estudiante, estado);
    }

    @GetMapping("/pendientes")
    public Map<String, Long> contarPendientes(
            @RequestParam @Positive Integer periodoId) {
        return Map.of("pendientes", servicio.contarPendientes(periodoId));
    }
}

