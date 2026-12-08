package cr.ac.cuc.nuevoavatar.persona5.academico;

import jakarta.persistence.Column;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Table(name = "Grupo", schema = "academico")
public class Grupo {

    @Id
    @Column(name = "GrupoId")
    private Integer id;

    @Column(name = "CursoId", nullable = false)
    private Integer cursoId;

    @Column(name = "PeriodoId", nullable = false)
    private Integer periodoId;

    @Column(name = "NumeroGrupo")
    private Integer numeroGrupo;

    @Column(name = "ProfesorId")
    private Integer profesorId;

    @Column(name = "Horario")
    private String horario;

    @Column(name = "Cupo")
    private Integer cupo;

    public Integer getId() { return id; }
    public Integer getCursoId() { return cursoId; }
    public Integer getPeriodoId() { return periodoId; }
    public Integer getNumeroGrupo() { return numeroGrupo; }
    public Integer getProfesorId() { return profesorId; }
    public String getHorario() { return horario; }
    public Integer getCupo() { return cupo; }
}

