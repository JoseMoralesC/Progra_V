package cr.ac.cuc.nuevoavatar.persona5.factura;

import tools.jackson.databind.json.JsonMapper;
import static cr.ac.cuc.nuevoavatar.integracion.AuditoriaFiable.registrarMovimientoHttp;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

import cr.ac.cuc.nuevoavatar.persona5.matricula.Matricula;
import cr.ac.cuc.nuevoavatar.persona5.matricula.MatriculaRepository;
import cr.ac.cuc.nuevoavatar.persona5.seguridad.SeguridadClient;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

@Service
public class FacturaService {
    private static final JsonMapper JSON = JsonMapper.builder().build();

    private static final BigDecimal COSTO_CURSO = new BigDecimal("30000.00");
    private static final BigDecimal IMPUESTO = new BigDecimal("0.02");
    private static final String DETALLE = "Servicios estudiantiles";
    private static final Set<String> ESTADOS = Set.of(
        Factura.PENDIENTE, Factura.PAGADA, Factura.ANULADA);

    private final FacturaRepository facturas;
    private final FacturaDetalleRepository detalles;
    private final MatriculaRepository matriculas;
    private final SeguridadClient seguridad;
    private final org.springframework.jdbc.core.JdbcTemplate jdbc;

    public FacturaService(
            FacturaRepository facturas,
            FacturaDetalleRepository detalles,
            MatriculaRepository matriculas,
            SeguridadClient seguridad,
            org.springframework.jdbc.core.JdbcTemplate jdbc) {
        this.facturas = facturas;
        this.detalles = detalles;
        this.matriculas = matriculas;
        this.seguridad = seguridad;
        this.jdbc = jdbc;
    }

    @Transactional
    public FacturaResponse crear(CrearFacturaRequest request) {
        // JDBC usa transacciones implicitas: sp_getapplock por si solo no las inicia.
        Integer bloqueo=jdbc.queryForObject("DECLARE @inicio int;SELECT @inicio=COUNT(*) FROM finanzas.Factura WHERE FacturaId=-1;DECLARE @r int;EXEC @r=sys.sp_getapplock @Resource=?,@LockMode='Exclusive',@LockOwner='Transaction',@LockTimeout=5000;SELECT @r",Integer.class,"factura-matricula:"+request.matriculaId());
        if(bloqueo==null || bloqueo<0)throw new ResponseStatusException(HttpStatus.CONFLICT,"Otra factura se esta creando para la matricula");
        Matricula matricula = matriculas.findById(request.matriculaId()).orElseThrow(() ->
            invalido("La matricula no existe")
        );
        if (!Matricula.ACTIVA.equals(matricula.getEstado())) {
            throw invalido("La matricula no esta activa");
        }
        if (facturas.existsByMatriculaIdAndEstadoNot(
                request.matriculaId(),
                Factura.ANULADA)) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "Ya existe una factura activa para esta matricula"
            );
        }

        Factura factura = new Factura();
        factura.setMatriculaId(matricula.getId());
        factura.setIdentificacionEstudiante(matricula.getIdentificacionEstudiante());
        factura.setPeriodoId(matricula.getPeriodoId());
        factura.setSubtotal(COSTO_CURSO);
        factura.setImpuesto(COSTO_CURSO.multiply(IMPUESTO).setScale(2, RoundingMode.HALF_UP));
        factura.setTotal(factura.getSubtotal().add(factura.getImpuesto()));
        factura.setEstado(Factura.PENDIENTE);
        factura.setFechaFactura(LocalDateTime.now());

        Factura guardada = facturas.saveAndFlush(factura);
        FacturaDetalle detalle = new FacturaDetalle();
        detalle.setFacturaId(guardada.getId());
        detalle.setDescripcion(DETALLE);
        detalle.setMonto(COSTO_CURSO);

        var actual = FacturaResponse.desde(
            guardada,
            List.of(detalles.saveAndFlush(detalle))
        );
        registrarMovimientoHttp("Creación de factura: " + JSON.writeValueAsString(actual));
        return actual;
    }

    @Transactional
    public FacturaResponse reversar(Integer id, ReversarFacturaRequest request) {
        Factura factura = facturas.bloquearPorId(id).orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND,"Factura no encontrada"));
        var anterior = respuesta(factura);
        if (Factura.PAGADA.equals(factura.getEstado())) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "No se puede reversar una factura pagada"
            );
        }
        if (Factura.ANULADA.equals(factura.getEstado())) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "La factura ya se encuentra anulada"
            );
        }
        String motivo = request.motivo().trim();
        factura.setEstado(Factura.ANULADA);
        factura.setMotivoAnulacion(motivo);
        Factura guardada = facturas.saveAndFlush(factura);
        var actual = respuesta(guardada);
        registrarMovimientoHttp("Modificación de factura. Anterior: " + JSON.writeValueAsString(anterior)
            + " Actual: " + JSON.writeValueAsString(actual));
        return actual;
    }

    @Transactional(readOnly = true)
    public FacturaResponse obtener(Integer id) {
        return respuesta(buscarO404(id));
    }

    @Transactional(readOnly = true)
    public List<MatriculaFacturableResponse> listarMatriculasDisponibles() {
        var facturadas = new HashSet<>(facturas.matriculasConFacturaVigente(Factura.ANULADA));
        return matriculas.findByEstado(Matricula.ACTIVA).stream()
            .filter(matricula -> !facturadas.contains(matricula.getId()))
            .map(MatriculaFacturableResponse::desde)
            .toList();
    }

    @Transactional(readOnly = true)
    public List<FacturaResponse> listar(Integer periodoId, String estudiante, String estado) {
        String estudianteFiltro = estudiante == null || estudiante.isBlank()
            ? null : estudiante.strip();
        String estadoFiltro = estado == null || estado.isBlank()
            ? null : estado.strip().toUpperCase(Locale.ROOT);
        if (estadoFiltro != null && !ESTADOS.contains(estadoFiltro)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "El estado de factura no es válido");
        }
        return respuestas(facturas.filtrar(periodoId, estudianteFiltro, estadoFiltro));
    }

    @Transactional(readOnly = true)
    public List<FacturaResponse> listarPropias(Integer periodoId, String estado,
            String token, String usuario) {
        String identificacion = identidadEstudiante(token, usuario);
        String estadoFiltro = normalizarEstado(estado);
        return respuestas(facturas.filtrarPropias(identificacion, periodoId, estadoFiltro));
    }

    @Transactional(readOnly = true)
    public FacturaResponse obtenerPropia(Integer id, String token, String usuario) {
        String identificacion = identidadEstudiante(token, usuario);
        Factura factura = facturas.findByIdAndIdentificacionEstudiante(id, identificacion)
            .orElseThrow(() -> new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "Factura no encontrada"
            ));
        return respuesta(factura);
    }

    @Transactional(readOnly = true)
    public long contarPendientes(Integer periodoId) {
        return facturas.countByPeriodoIdAndEstado(periodoId, Factura.PENDIENTE);
    }

    private Factura buscarO404(Integer id) {
        return facturas.findById(id).orElseThrow(() ->
            new ResponseStatusException(HttpStatus.NOT_FOUND, "Factura no encontrada")
        );
    }

    private List<FacturaResponse> respuestas(List<Factura> listado) {
        // Acota los parámetros de cada consulta por debajo del límite de SQL Server.
        final int tamanoLote = 1000;
        var ids = listado.stream().map(Factura::getId).toList();
        var detallesPorFactura = new HashMap<Integer, List<FacturaDetalle>>();
        for (int inicio = 0; inicio < ids.size(); inicio += tamanoLote) {
            var lote = ids.subList(inicio, Math.min(inicio + tamanoLote, ids.size()));
            for (var detalle : detalles.findByFacturaIdInOrderByIdAsc(lote)) {
                detallesPorFactura.computeIfAbsent(detalle.getFacturaId(), id -> new ArrayList<>()).add(detalle);
            }
        }
        return listado.stream()
            .map(factura -> FacturaResponse.desde(factura,
                detallesPorFactura.getOrDefault(factura.getId(), List.of())))
            .toList();
    }

    private FacturaResponse respuesta(Factura factura) {
        return FacturaResponse.desde(
            factura,
            detalles.findByFacturaId(factura.getId())
        );
    }

    private String normalizarEstado(String estado) {
        String estadoFiltro = estado == null || estado.isBlank()
            ? null : estado.strip().toUpperCase(Locale.ROOT);
        if (estadoFiltro != null && !ESTADOS.contains(estadoFiltro)) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "El estado de factura no es válido");
        }
        return estadoFiltro;
    }

    private String identidadEstudiante(String token, String usuario) {
        SeguridadClient.SesionActual sesion = seguridad.obtenerSesion(token);
        if (!sesion.usuarioID().equalsIgnoreCase(usuario)) {
            throw new ResponseStatusException(
                HttpStatus.UNAUTHORIZED,
                "La identidad de sesión no coincide con el token"
            );
        }
        if (!"ESTUDIANTE".equals(sesion.rol().strip().toUpperCase(Locale.ROOT))) {
            throw new ResponseStatusException(
                HttpStatus.FORBIDDEN,
                "La operación requiere el rol ESTUDIANTE"
            );
        }
        if (sesion.estudianteId() == null || sesion.estudianteId().isBlank()
                || sesion.identificacion() == null || sesion.identificacion().isBlank()) {
            throw new ResponseStatusException(
                HttpStatus.NOT_FOUND,
                "No hay un expediente vinculado a la sesión"
            );
        }
        if (!sesion.estudianteId().equals(sesion.identificacion())) {
            throw new ResponseStatusException(
                HttpStatus.CONFLICT,
                "El vínculo de sesión con el expediente es inconsistente"
            );
        }
        return sesion.estudianteId();
    }

    private ResponseStatusException invalido(String mensaje) {
        return new ResponseStatusException(HttpStatus.UNPROCESSABLE_CONTENT, mensaje);
    }
}

