using NuevoAvatar.Seguridad.Models;

namespace NuevoAvatar.Gateway;

// Captura rechazos del Gateway y errores del destino sin almacenar cuerpos ni credenciales.
public sealed class AuditoriaFallosGateway(RequestDelegate next, ILogger<AuditoriaFallosGateway> log)
{
    public const string ServicioEnviado = "gateway.servicioEnviado";
    private const string RutaMatriculaPropia = "/gateway/mat/matricula/propia";
    private static readonly HashSet<string> AuditanRespuesta = [
        "Usuario", "Institucion", "Profesor", "Carrera", "Matricula", "Notas", "Factura", "Pago", "Notificacion", "Curso"
    ];
    public async Task InvokeAsync(HttpContext context, NuevoAvatar.Integracion.IAuditoriaLocal auditoria)
    {
        await next(context);
        if (context.Response.StatusCode < 400) return;
        bool rutaMatriculaPropia = string.Equals(context.Request.Path.Value, RutaMatriculaPropia, StringComparison.Ordinal) ||
            string.Equals(context.Request.Path.Value, RutaMatriculaPropia + "/opciones", StringComparison.Ordinal);
        if (context.Items["sesion"] is not SesionActual sesion)
        {
            // Si Autenticación no responde, la identidad no puede verificarse. Registrar solo
            // el fallo técnico de WEB5 como evento del sistema; nunca guardar el Bearer recibido.
            if (rutaMatriculaPropia && context.Response.StatusCode >= 500)
                await RegistrarSeguro(auditoria, "sistema",
                    $"WEB5: {context.Request.Method} /matricula/propia. Error técnico previo a sesión. HTTP {context.Response.StatusCode}", log);
            return;
        }
        // Estos servicios ya registran su respuesta final; los rechazos previos del Gateway sí se auditan aquí.
        if (context.Items[ServicioEnviado] is string servicio && AuditanRespuesta.Contains(servicio) &&
            context.Response.StatusCode != 502) return;
        var ruta = CatalogoRutas.Todas.OrderByDescending(r => r.Externa.Length).FirstOrDefault(r =>
            r.Modulo is not null && r.Servicio != "Bitacora" && r.Verbos.Contains(context.Request.Method) &&
            (context.Request.Path == r.Externa || r.Subrutas && context.Request.Path.StartsWithSegments(r.Externa)));
        string? destino = ruta?.Interna;
        if (destino is null && rutaMatriculaPropia) destino = "/matricula/propia";
        if (destino is null) return;
        await RegistrarSeguro(auditoria, sesion.UsuarioID,
            $"{context.Request.Method} {destino}. Estado HTTP: {context.Response.StatusCode}", log);
    }

    private static async Task RegistrarSeguro(NuevoAvatar.Integracion.IAuditoriaLocal auditoria,
        string usuario, string descripcion, ILogger log)
    {
        try { await auditoria.Registrar(usuario, descripcion); }
        catch (Exception)
        {
            log.LogError("No fue posible registrar el fallo de una operación WEB5 en Bitácora.");
        }
    }
}
