package cr.ac.cuc.nuevoavatar.persona5.academico;

import java.time.LocalDate;

import jakarta.persistence.Column;
import jakarta.persistence.Id;
import jakarta.persistence.Table;

@Table(name = "Periodo", schema = "academico")
public class Periodo {

    @Id
    @Column(name = "PeriodoId")
    private Integer id;

    @Column(name = "FechaInicio", nullable = false)
    private LocalDate fechaInicio;

    @Column(name = "FechaFin", nullable = false)
    private LocalDate fechaFin;

    @Column(name = "Anio")
    private Integer anio;

    @Column(name = "NumeroPeriodo")
    private Integer numeroPeriodo;

    public Integer getId() { return id; }
    public Integer getAnio() { return anio; }
    public Integer getNumeroPeriodo() { return numeroPeriodo; }
    public LocalDate getFechaInicio() { return fechaInicio; }
    public void setFechaInicio(LocalDate fechaInicio) { this.fechaInicio = fechaInicio; }
    public LocalDate getFechaFin() { return fechaFin; }
    public void setFechaFin(LocalDate fechaFin) { this.fechaFin = fechaFin; }
}

