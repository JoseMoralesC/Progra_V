namespace NuevoAvatar.Grupo.Nuevo.Services;

public interface ISeguridadService
{
    Task<SesionGrupo?> ObtenerSesionAsync(string token);

    Task RegistrarBitacoraAsync(
        string token,
        string usuario,
        string descripcion);
}
public record SesionGrupo(string UsuarioID, string Rol, int? ProfesorId);
