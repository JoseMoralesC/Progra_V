package cr.ac.cuc.nuevoavatar.persona5.academico;

import jakarta.persistence.Column;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Table(name = "Curso", schema = "academico")
public class Curso {

    @Id
    @Column(name = "CursoId")
    private Integer id;

    @Column(name = "CarreraId")
    private Integer carreraId;

    @Column(name = "Nivel")
    private Integer nivel;

    @Column(name = "Nombre")
    private String nombre;

    public Integer getId() { return id; }
    public Integer getCarreraId() { return carreraId; }
    public Integer getNivel() { return nivel; }
    public String getNombre() { return nombre; }
}

