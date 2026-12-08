using System.Net;
using System.Net.Http.Headers;
using System.Net.Http.Json;
using System.Text.Json;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Filters;
using NuevoAvatar.Integracion;
using NuevoAvatar.Seguridad.Abstract;
using NuevoAvatar.Seguridad.Models;

namespace NuevoAvatarSeguridad.Filters
{
    public class TokenAuthorizeAttribute : Attribute, IAsyncAuthorizationFilter
    {
        public async Task OnAuthorizationAsync(AuthorizationFilterContext context)
        {
            var http = context.HttpContext;
            var header = http.Request.Headers.Authorization.ToString();
            var token = header.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase)
                ? header.Substring(7).Trim()
                : header.Trim();

            var auth = http.RequestServices.GetRequiredService<IAuthService>();
            var email = string.IsNullOrWhiteSpace(token) ? null : auth.ValidarToken(token);
            if (email == null)
            {
                context.Result = new UnauthorizedObjectResult("No autorizado");
                return;
            }
            http.Items["usuario"] = email;

            // El gateway usa la clave interna para el resumen ya filtrado del dashboard.
            // Las lecturas directas siempre comprueban el rol vigente de la sesion.
            if (HttpMethods.IsGet(http.Request.Method))
            {
                http.Response.Headers.CacheControl = "no-store";
                if (ConsultaAutomatica.EsCargaDashboard(http, StatusCodes.Status200OK)) return;
                try
                {
                    var clientes = http.RequestServices.GetRequiredService<IHttpClientFactory>();
                    using var cliente = clientes.CreateClient("bitacora-autenticacion");
                    using var solicitud = new HttpRequestMessage(HttpMethod.Get, "/sesion");
                    solicitud.Headers.Authorization = new AuthenticationHeaderValue("Bearer", token);
                    using var respuesta = await cliente.SendAsync(solicitud, http.RequestAborted);
                    if (respuesta.StatusCode == HttpStatusCode.Unauthorized)
                    {
                        context.Result = new UnauthorizedObjectResult("No autorizado");
                        return;
                    }
                    if (respuesta.StatusCode == HttpStatusCode.Forbidden)
                    {
                        context.Result = new StatusCodeResult(StatusCodes.Status403Forbidden);
                        return;
                    }
                    respuesta.EnsureSuccessStatusCode();
                    var sesion = await respuesta.Content.ReadFromJsonAsync<SesionActual>(cancellationToken: http.RequestAborted);
                    if (sesion is null || !string.Equals(sesion.UsuarioID, email, StringComparison.OrdinalIgnoreCase) || sesion.Rol != "ADMINISTRADOR")
                        context.Result = new StatusCodeResult(StatusCodes.Status403Forbidden);
                }
                catch (Exception error) when (error is HttpRequestException or TaskCanceledException or JsonException)
                {
                    http.RequestAborted.ThrowIfCancellationRequested();
                    context.Result = new ObjectResult(new { error = "No fue posible comprobar la autorización." }) { StatusCode = 503 };
                }
            }
        }
    }
}
