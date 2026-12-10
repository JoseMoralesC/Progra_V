package cr.ac.cuc.nuevoavatar.persona5.pago;
import tools.jackson.databind.json.JsonMapper;
import static cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable.registrarMovimientoHttp;
import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;
import cr.ac.cuc.nuevoavatar.persona5.factura.Factura;
import cr.ac.cuc.nuevoavatar.persona5.factura.FacturaRepository;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SeguridadClient;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.support.TransactionTemplate;
import org.springframework.web.server.ResponseStatusException;
@Service
public class PagoService {
    private static final JsonMapper JSON = JsonMapper.builder().build();
    private final PagoRepository pagos;private final FacturaRepository facturas;
    private final OperacionPagoService operaciones;private final TransactionTemplate tx;private final SeguridadClient seguridad;
    public PagoService(PagoRepository pagos,FacturaRepository facturas,OperacionPagoService operaciones,SeguridadClient seguridad,org.springframework.transaction.PlatformTransactionManager manager){this.pagos=pagos;this.facturas=facturas;this.operaciones=operaciones;this.seguridad=seguridad;this.tx=new TransactionTemplate(manager);}
    public PagoResponse crear(CrearPagoRequest request){
        var op=tx.execute(status->{
            operaciones.bloquear(request.facturaId());
            var pendiente=operaciones.pendiente(request.facturaId());
            if(pendiente.isPresent()){
                if(!"PAGO".equals(pendiente.get().tipo()))throw conflicto("Hay un reverso pendiente");
                validarMonto(request.monto(), buscar(pendiente.get().pagoId()).getMonto());
                return pendiente.get();
            }
            var factura=facturas.findById(request.facturaId()).orElseThrow(()->invalido("La factura no existe"));
            if(!Factura.PENDIENTE.equals(factura.getEstado()))throw conflicto("Solo se pueden pagar facturas pendientes");
            validarMonto(request.monto(), factura.getTotal());
            if(pagos.existsByFacturaIdAndEstado(request.facturaId(),Pago.APLICADO))throw conflicto("Ya existe un pago aplicado");
            var pago=new Pago();pago.setFacturaId(request.facturaId());pago.setPeriodoId(factura.getPeriodoId());pago.setMonto(factura.getTotal());pago.setEstado(Pago.APLICADO);pago.setFechaPago(LocalDateTime.now());
            pago=pagos.saveAndFlush(pago);
            registrarMovimientoHttp("Creación de pago. Conciliación de factura pendiente: " + JSON.writeValueAsString(PagoResponse.desde(pago)));
            return operaciones.crear(pago.getId(),pago.getFacturaId(),false);
        });
        operaciones.exigirCompletada(op);return obtener(op.pagoId());
    }
    public PagoResponse reversar(Integer id,ReversarPagoRequest request){
        var op=tx.execute(status->{
            var pago=buscar(id);operaciones.bloquear(pago.getFacturaId());
            var pendiente=operaciones.pendiente(pago.getFacturaId());
            if(pendiente.isPresent()){
                if(!"REVERSO".equals(pendiente.get().tipo()) || pendiente.get().pagoId()!=id.intValue())throw conflicto("Hay otra operacion pendiente");
                return pendiente.get();
            }
            if(Pago.ANULADO.equals(pago.getEstado()))throw conflicto("El pago ya esta anulado");
            var factura=facturas.findById(pago.getFacturaId()).orElseThrow(()->invalido("La factura no existe"));
            if(!Factura.PAGADA.equals(factura.getEstado()))throw conflicto("La factura no esta pagada");
            var anterior=PagoResponse.desde(pago);
            String motivo=request.motivo().strip();
            pago.setEstado(Pago.ANULADO);pago.setMotivoReversion(motivo);pagos.saveAndFlush(pago);
            registrarMovimientoHttp("Modificación de pago. Conciliación de factura pendiente. Anterior: "
                + JSON.writeValueAsString(anterior) + " Actual: " + JSON.writeValueAsString(PagoResponse.desde(pago)));
            return operaciones.crear(pago.getId(),pago.getFacturaId(),true);
        });
        operaciones.exigirCompletada(op);return obtener(id);
    }
    public PagoResponse obtener(Integer id){return PagoResponse.desde(buscar(id));}
    public List<FacturaPagableResponse> listarFacturasPendientes(){
        return facturas.filtrar(Map.of("Estado",Factura.PENDIENTE)).stream()
            .filter(factura->factura.getTotal()!=null && factura.getTotal().compareTo(BigDecimal.ZERO)>0)
            .filter(factura->!pagos.existsByFacturaIdAndEstado(factura.getId(),Pago.APLICADO))
            .map(FacturaPagableResponse::desde)
            .toList();
    }
    public List<PagoResponse> listarPorPeriodo(Integer periodoId){return pagos.findByPeriodoId(periodoId).stream().map(PagoResponse::desde).toList();}
    public List<PagoPropioResponse> listarPropios(Integer facturaId,String token,String usuario){
        validarFacturaPropia(facturaId,identidadEstudiante(token,usuario));
        var pendiente=operaciones.pendiente(facturaId);
        return pagos.findByFacturaIdOrderByFechaPagoDesc(facturaId).stream()
            .map(pago->PagoPropioResponse.desde(pago,pendiente
                .filter(op->pago.getId()!=null && op.pagoId()==pago.getId())
                .map(OperacionPagoService.Operacion::tipo)
                .orElse(null)))
            .toList();
    }
    public PagoPropioResponse obtenerPropio(Integer id,String token,String usuario){
        Pago pago=buscar(id);
        validarFacturaPropia(pago.getFacturaId(),identidadEstudiante(token,usuario));
        String tipoPendiente=operaciones.pendiente(pago.getFacturaId())
            .filter(op->pago.getId()!=null && op.pagoId()==pago.getId())
            .map(OperacionPagoService.Operacion::tipo)
            .orElse(null);
        return PagoPropioResponse.desde(pago,tipoPendiente);
    }
    private void validarFacturaPropia(Integer facturaId,String identificacion){
        Factura factura=facturas.findById(facturaId).orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND,"Pago no encontrado"));
        if(factura.getIdentificacionEstudiante()==null || !factura.getIdentificacionEstudiante().equals(identificacion))
            throw new ResponseStatusException(HttpStatus.NOT_FOUND,"Pago no encontrado");
    }
    private String identidadEstudiante(String token,String usuario){
        SeguridadClient.SesionActual sesion=seguridad.obtenerSesion(token);
        if(!sesion.usuarioID().equalsIgnoreCase(usuario))throw new ResponseStatusException(HttpStatus.UNAUTHORIZED,"La identidad de sesión no coincide con el token");
        if(!"ESTUDIANTE".equals(sesion.rol().strip().toUpperCase(Locale.ROOT)))throw new ResponseStatusException(HttpStatus.FORBIDDEN,"La operación requiere el rol ESTUDIANTE");
        if(sesion.estudianteId()==null || sesion.estudianteId().isBlank() || sesion.identificacion()==null || sesion.identificacion().isBlank())
            throw new ResponseStatusException(HttpStatus.NOT_FOUND,"No hay un expediente vinculado a la sesión");
        if(!sesion.estudianteId().equals(sesion.identificacion()))throw new ResponseStatusException(HttpStatus.CONFLICT,"El vínculo de sesión con el expediente es inconsistente");
        return sesion.estudianteId();
    }
    private Pago buscar(Integer id){return pagos.findById(id).orElseThrow(()->new ResponseStatusException(HttpStatus.NOT_FOUND,"Pago no encontrado"));}
    private void validarMonto(BigDecimal solicitado, BigDecimal total) {
        if (total == null || total.signum() <= 0) throw invalido("La factura no tiene un monto válido");
        if (solicitado != null && solicitado.compareTo(total) != 0) throw invalido("El monto debe cancelar el total de la factura");
    }
    private ResponseStatusException conflicto(String m){return new ResponseStatusException(HttpStatus.CONFLICT,m);}
    private ResponseStatusException invalido(String m){return new ResponseStatusException(HttpStatus.UNPROCESSABLE_CONTENT,m);}
}
