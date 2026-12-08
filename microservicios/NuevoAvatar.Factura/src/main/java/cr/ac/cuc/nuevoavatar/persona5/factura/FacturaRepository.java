package cr.ac.cuc.nuevoavatar.persona5.factura;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;

public interface FacturaRepository extends JpaRepository<Factura, Integer> {

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @org.springframework.data.jpa.repository.Query("select f from Factura f where f.id=?1")
    java.util.Optional<Factura> bloquearPorId(Integer id);

    @org.springframework.data.jpa.repository.Query("""
            SELECT f FROM Factura f
            WHERE (:periodoId IS NULL OR f.periodoId = :periodoId)
              AND (:estudiante IS NULL OR LOWER(f.identificacionEstudiante) LIKE LOWER(CONCAT('%', :estudiante, '%')))
              AND (:estado IS NULL OR f.estado = :estado)
            ORDER BY f.fechaFactura DESC, f.id DESC
            """)
    List<Factura> filtrar(
            @org.springframework.data.repository.query.Param("periodoId") Integer periodoId,
            @org.springframework.data.repository.query.Param("estudiante") String estudiante,
            @org.springframework.data.repository.query.Param("estado") String estado);

    @org.springframework.data.jpa.repository.Query("""
            SELECT f FROM Factura f
            WHERE f.identificacionEstudiante = :identificacion
              AND (:periodoId IS NULL OR f.periodoId = :periodoId)
              AND (:estado IS NULL OR f.estado = :estado)
            ORDER BY f.fechaFactura DESC, f.id DESC
            """)
    List<Factura> filtrarPropias(
            @org.springframework.data.repository.query.Param("identificacion") String identificacion,
            @org.springframework.data.repository.query.Param("periodoId") Integer periodoId,
            @org.springframework.data.repository.query.Param("estado") String estado);

    Optional<Factura> findByIdAndIdentificacionEstudiante(
            Integer id, String identificacionEstudiante);

    long countByPeriodoIdAndEstado(Integer periodoId, String estado);

    boolean existsByMatriculaIdAndEstadoNot(Integer matriculaId, String estado);

    @org.springframework.data.jpa.repository.Query("SELECT DISTINCT f.matriculaId FROM Factura f WHERE f.estado <> :estado")
    List<Integer> matriculasConFacturaVigente(@org.springframework.data.repository.query.Param("estado") String estado);
}

