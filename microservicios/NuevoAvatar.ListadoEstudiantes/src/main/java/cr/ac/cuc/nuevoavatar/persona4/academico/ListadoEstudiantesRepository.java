package cr.ac.cuc.nuevoavatar.persona4.academico;

import cr.ac.cuc.nuevoavatar.integracion.DatosRemotos;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.stream.Collectors;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Repository;
import org.springframework.web.server.ResponseStatusException;
import static cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.entero;
import static cr.ac.cuc.nuevoavatar.integracion.DatosRemotos.texto;

@Repository
public class ListadoEstudiantesRepository {
    private final DatosRemotos datos;

    public ListadoEstudiantesRepository(DatosRemotos datos) {
        this.datos = datos;
    }

    public List<Periodo> obtenerPeriodos() {
        return datos.listar("Periodo", "Periodo", Map.of()).stream()
                .map(p -> new Periodo(entero(p, "PeriodoId"), entero(p, "Anio"), entero(p, "NumeroPeriodo")))
                .sorted(Comparator.comparingInt(Periodo::anio).thenComparingInt(Periodo::numero).reversed())
                .toList();
    }

    public List<ListadoEstudianteResponse> obtenerListado(Integer periodoId) {
        var matriculas = datos.listar("Matricula", "Matricula", Map.of("PeriodoId", periodoId, "Estado", "ACTIVA"));
        if (matriculas.isEmpty()) return List.of();

        var grupos = indexar(datos.listar("Grupo", "Grupo", Map.of("PeriodoId", periodoId)), "GrupoId");
        var cursos = indexar(datos.listar("Curso", "Curso", Map.of()), "CursoId");
        var carreras = indexar(datos.listar("Carrera", "Carrera", Map.of()), "CarreraId");
        var identificaciones = matriculas.stream().map(m -> normalizarIdentificacion(m, "IdentificacionEstudiante"))
                .collect(Collectors.toSet());
        var estudiantes = new HashMap<String, Map<String, Object>>();
        for (var expediente : datos.listar("Expediente", "Estudiante", Map.of())) {
            String id = normalizarIdentificacion(expediente, "Identificacion");
            if (identificaciones.contains(id)) estudiantes.put(id, expediente);
        }

        var resultado = new ArrayList<ListadoEstudianteResponse>();
        for (var matricula : matriculas) {
            int grupoId = entero(matricula, "GrupoId");
            int cursoId = entero(matricula, "CursoId");
            var grupo = grupos.get(grupoId);
            if (!Objects.equals(periodoId, entero(matricula, "PeriodoId")) || grupo == null
                    || cursoId != entero(grupo, "CursoId") || !"ACTIVA".equals(texto(matricula, "Estado"))) continue;
            var curso = exigir(cursos.get(cursoId), "curso");
            int carreraId = entero(curso, "CarreraId");
            var carrera = exigir(carreras.get(carreraId), "carrera");
            var estudiante = exigir(estudiantes.get(normalizarIdentificacion(matricula, "IdentificacionEstudiante")), "expediente");
            resultado.add(new ListadoEstudianteResponse(texto(estudiante, "TipoIdentificacion"),
                    texto(estudiante, "Identificacion"), texto(estudiante, "NombreCompleto"), texto(carrera, "Nombre"),
                    texto(curso, "Nombre"), entero(grupo, "NumeroGrupo"), entero(matricula, "MatriculaId"),
                    carreraId, cursoId, grupoId));
        }
        return resultado;
    }

    private Map<Integer, Map<String, Object>> indexar(List<Map<String, Object>> filas, String llave) {
        return filas.stream().collect(Collectors.toMap(fila -> entero(fila, llave), fila -> fila));
    }

    private String normalizarIdentificacion(Map<String, Object> fila, String campo) {
        String identificacion = texto(fila, campo);
        if (identificacion == null || identificacion.isBlank()) {
            throw new ResponseStatusException(HttpStatus.SERVICE_UNAVAILABLE, "Identificación estudiantil incompleta");
        }
        return identificacion.trim().toUpperCase(Locale.ROOT);
    }

    private Map<String, Object> exigir(Map<String, Object> fila, String recurso) {
        if (fila == null) {
            throw new ResponseStatusException(HttpStatus.INTERNAL_SERVER_ERROR,
                    "No fue posible relacionar la matrícula con su " + recurso);
        }
        return fila;
    }

    public record Periodo(int id, int anio, int numero) {}
}
