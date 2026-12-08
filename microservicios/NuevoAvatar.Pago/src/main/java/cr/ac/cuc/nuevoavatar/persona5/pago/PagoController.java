package cr.ac.cuc.nuevoavatar.persona5.pago;

import java.net.URI;
import java.util.List;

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
@RequestMapping("/pago")
public class PagoController {

    private final PagoService servicio;

    public PagoController(PagoService servicio) {
        this.servicio = servicio;
    }

    @PostMapping
    public ResponseEntity<PagoResponse> crear(
            @Valid @RequestBody CrearPagoRequest request) {
        PagoResponse creado = servicio.crear(request);
        return ResponseEntity.created(URI.create("/pago/" + creado.id())).body(creado);
    }

    @PutMapping("/{id}/reversar")
    public PagoResponse reversar(
            @PathVariable Integer id,
            @Valid @RequestBody ReversarPagoRequest request) {
        return servicio.reversar(id, request);
    }

    @GetMapping("/{id}")
    public PagoResponse obtener(@PathVariable Integer id) {
        return servicio.obtener(id);
    }

    @GetMapping("/opciones")
    public List<FacturaPagableResponse> listarFacturasPendientes() {
        return servicio.listarFacturasPendientes();
    }

    @GetMapping("/propio")
    public List<PagoPropioResponse> listarPropios(
            @RequestParam @Positive Integer facturaId,
            @RequestAttribute(AutorizacionInterceptor.TOKEN_ATTRIBUTE) String token,
            @RequestAttribute(AutorizacionInterceptor.USER_ATTRIBUTE) String usuario) {
        return servicio.listarPropios(facturaId, token, usuario);
    }

    @GetMapping("/propio/{id}")
    public PagoPropioResponse obtenerPropio(
            @PathVariable @Positive Integer id,
            @RequestAttribute(AutorizacionInterceptor.TOKEN_ATTRIBUTE) String token,
            @RequestAttribute(AutorizacionInterceptor.USER_ATTRIBUTE) String usuario) {
        return servicio.obtenerPropio(id, token, usuario);
    }

    @GetMapping
    public List<PagoResponse> listarPorPeriodo(
            @RequestParam @Positive Integer periodoId) {
        return servicio.listarPorPeriodo(periodoId);
    }
}

