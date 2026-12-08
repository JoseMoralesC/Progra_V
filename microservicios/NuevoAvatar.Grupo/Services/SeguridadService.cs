using System.Net.Http.Headers;
using System.Net.Http.Json;

namespace NuevoAvatar.Grupo.Nuevo.Services;

public class SeguridadService : ISeguridadService
{
    private readonly HttpClient _httpClient;
    private readonly NuevoAvatar.Integracion.AuditoriaLocal _auditoria;

    public SeguridadService(HttpClient httpClient, NuevoAvatar.Integracion.AuditoriaLocal auditoria)
    {
        _httpClient = httpClient;
        _auditoria = auditoria;
    }

    public async Task<SesionGrupo?> ObtenerSesionAsync(string token)
    {
        using var request = new HttpRequestMessage(HttpMethod.Get, "/sesion");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
        using var response = await _httpClient.SendAsync(request);
        if (response.StatusCode is System.Net.HttpStatusCode.Unauthorized or System.Net.HttpStatusCode.Forbidden) return null;
        response.EnsureSuccessStatusCode();
        return await response.Content.ReadFromJsonAsync<SesionGrupo>();
    }

    public async Task RegistrarBitacoraAsync(
        string token,
        string usuario,
        string descripcion)
    {
        await _auditoria.Registrar(usuario, descripcion);
    }
}