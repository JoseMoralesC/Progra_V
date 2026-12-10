package cr.ac.cuc.nuevoavatar.persona4.academico;

import java.util.List;
import cr.ac.cuc.nuevoavatar.persona4.seguridad.BitacoraService;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ListadoEstudiantesService {
    private final ListadoEstudiantesRepository repositorio;
    private final BitacoraService bitacora;

    public ListadoEstudiantesService(ListadoEstudiantesRepository repositorio, BitacoraService bitacora) {
        this.repositorio = repositorio;
        this.bitacora = bitacora;
    }

    public List<ListadoEstudiantesRepository.Periodo> periodos() {
        return repositorio.obtenerPeriodos();
    }

    @Transactional(readOnly = true)
    public List<ListadoEstudianteResponse> obtener(Integer periodoId, String token, String usuario) {
        var resultado = repositorio.obtenerListado(periodoId);
        bitacora.consulta(token, usuario, "listado de estudiantes");
        return resultado;
    }
}
