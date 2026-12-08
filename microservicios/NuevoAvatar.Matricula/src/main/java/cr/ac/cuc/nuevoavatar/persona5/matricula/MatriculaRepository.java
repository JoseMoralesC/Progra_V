package cr.ac.cuc.nuevoavatar.persona5.matricula;

import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.data.jpa.repository.JpaRepository;

public interface MatriculaRepository extends JpaRepository<Matricula, Integer> {

    List<Matricula> findByCursoIdAndGrupoIdAndEstado(
        Integer cursoId,
        Integer grupoId,
        String estado
    );

    List<Matricula> findByIdentificacionEstudianteAndEstadoOrderByPeriodoIdDescFechaMatriculaDesc(
        String identificacionEstudiante,
        String estado
    );

    boolean existsByIdentificacionEstudianteAndCursoIdAndGrupoIdAndPeriodoIdAndEstado(
        String identificacionEstudiante,
        Integer cursoId,
        Integer grupoId,
        Integer periodoId,
        String estado
    );

    Optional<Matricula> findFirstByIdentificacionEstudianteAndCursoIdAndGrupoIdAndPeriodoIdAndEstado(
        String identificacionEstudiante,
        Integer cursoId,
        Integer grupoId,
        Integer periodoId,
        String estado
    );

    Optional<Matricula> findFirstByIdentificacionEstudianteAndCursoIdAndGrupoIdAndEstado(
        String identificacionEstudiante,
        Integer cursoId,
        Integer grupoId,
        String estado
    );

    List<Matricula> findByIdentificacionEstudianteOrderByFechaMatriculaDesc(String identificacionEstudiante);

    /**
     * Toma un bloqueo de rango sobre el índice de grupo del esquema existente.
     * El llamador debe mantener una transacción hasta persistir la matrícula.
     */
    @Query(value = "SELECT COUNT_BIG(1) FROM [matricula].[Matricula] WITH (UPDLOCK, HOLDLOCK, INDEX([IX_Matricula_Grupo])) "
        + "WHERE [CursoId] = :cursoId AND [GrupoId] = :grupoId AND [PeriodoId] = :periodoId AND [Estado] = 'ACTIVA'",
        nativeQuery = true)
    long contarActivasGrupoBloqueando(
        @Param("cursoId") Integer cursoId,
        @Param("grupoId") Integer grupoId,
        @Param("periodoId") Integer periodoId);
}

