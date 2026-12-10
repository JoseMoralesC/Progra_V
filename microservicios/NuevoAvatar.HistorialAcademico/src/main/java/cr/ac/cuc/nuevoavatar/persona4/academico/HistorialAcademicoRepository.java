package cr.ac.cuc.nuevoavatar.persona4.academico;
import java.util.*;
import cr.ac.cuc.nuevoavatar.integracion.DatosRemotos;
import org.springframework.stereotype.Repository;
import static cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.*;
@Repository
public class HistorialAcademicoRepository {
    private final DatosRemotos datos;
    public record Alumno(String tipoIdentificacion, String identificacion, String nombre) {}

    public List<Alumno> alumnosDelProfesor(Integer profesorId) {
        var identificaciones = new LinkedHashSet<String>();
        for (var grupo : datos.listar("Grupo", "Grupo", Map.of("ProfesorId", profesorId))) {
            for (var matricula : datos.listar("Matricula", "Matricula",
                    Map.of("GrupoId", entero(grupo, "GrupoId"), "Estado", "ACTIVA"))) {
                identificaciones.add(texto(matricula, "IdentificacionEstudiante"));
            }
        }
        return identificaciones.stream().map(id -> datos.buscar("Expediente", "Estudiante", "Identificacion", id))
                .flatMap(Optional::stream)
                .map(alumno -> new Alumno(texto(alumno, "TipoIdentificacion"),
                        texto(alumno, "Identificacion"), texto(alumno, "NombreCompleto")))
                .sorted(Comparator.comparing(Alumno::nombre, Comparator.nullsLast(String.CASE_INSENSITIVE_ORDER))
                        .thenComparing(Alumno::identificacion)).toList();
    }
    public HistorialAcademicoRepository(DatosRemotos datos){this.datos=datos;}
    public boolean existeEstudiante(String tipo,String id){return !datos.listar("Expediente","Estudiante",Map.of("Identificacion",id,"TipoIdentificacion",tipo)).isEmpty();}
    public List<Intento> obtenerIntentos(String id, Integer profesorId){
        return datos.listar("Matricula","Matricula",Map.of("IdentificacionEstudiante",id,"Estado","ACTIVA")).stream()
            .filter(m -> profesorId == null || perteneceAlProfesor(entero(m,"GrupoId"),profesorId))
            .sorted(Comparator.comparingInt((Map<String,Object> r)->entero(r,"PeriodoId")).thenComparingInt(r->entero(r,"MatriculaId")))
            .map(m->{int curso=entero(m,"CursoId");
                var c=datos.buscar("Curso","Curso","CursoId",curso).orElseThrow(()->new IllegalStateException("Curso no encontrado"));
                int periodoId=entero(m,"PeriodoId");
                var periodo=datos.buscar("Periodo","Periodo","PeriodoId",periodoId);
                return new Intento(entero(m,"MatriculaId"),curso,entero(m,"GrupoId"),periodoId,
                        periodo.map(p -> entero(p,"Anio")).orElse(null),
                        periodo.map(p -> entero(p,"NumeroPeriodo")).orElse(null),texto(c,"Nombre"));}).toList();
    }
    private boolean perteneceAlProfesor(int grupoId, int profesorId) {
        return datos.buscar("Grupo","Grupo","GrupoId",grupoId)
                .map(grupo -> entero(grupo,"ProfesorId") == profesorId)
                .orElse(false);
    }
    public record Intento(Integer matriculaId,Integer cursoId,Integer grupoId,Integer periodoId,Integer anio,Integer numeroPeriodo,String nombreCurso){}
}
