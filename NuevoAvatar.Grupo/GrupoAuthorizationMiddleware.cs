using System.Text;
using System.Text.Json;
using NuevoAvatar.Grupo.Nuevo.Services;

namespace NuevoAvatar.Grupo.Nuevo;

public class GrupoAuthorizationMiddleware
{
    private readonly RequestDelegate _next;

    public GrupoAuthorizationMiddleware(RequestDelegate next)
    {
        _next = next;
    }

    public async Task InvokeAsync(
        HttpContext context,
        ISeguridadService seguridadService)
    {
        if(context.Request.Path.StartsWithSegments("/interno")){ await _next(context); return; }
        var authorization = context.Request.Headers.Authorization.ToString();

        if (string.IsNullOrWhiteSpace(authorization) ||
            !authorization.StartsWith("Bearer ", StringComparison.OrdinalIgnoreCase))
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            await context.Response.WriteAsync("No autorizado");
            return;
        }

        var token = authorization.Substring("Bearer ".Length).Trim();

        if (string.IsNullOrWhiteSpace(token))
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            await context.Response.WriteAsync("No autorizado");
            return;
        }

        SesionGrupo? sesion;
        try { sesion = await seguridadService.ObtenerSesionAsync(token); }
        catch (Exception ex) when (ex is HttpRequestException or TaskCanceledException or JsonException)
        {
            context.Response.StatusCode = StatusCodes.Status503ServiceUnavailable;
            await context.Response.WriteAsync("No se pudo comprobar la sesión.");
            return;
        }
        if (sesion is null)
        {
            context.Response.StatusCode = StatusCodes.Status401Unauthorized;
            return;
        }
        if (sesion.Rol != "ADMINISTRADOR" && (sesion.Rol != "PROFESOR" || sesion.ProfesorId is null or <= 0))
        {
            context.Response.StatusCode = StatusCodes.Status403Forbidden;
            return;
        }
        context.Items["token"] = token;
        context.Items["usuario"] = sesion.UsuarioID;
        context.Items["profesorId"] = sesion.Rol == "PROFESOR" ? sesion.ProfesorId : null;
        await _next(context);
    }
}
