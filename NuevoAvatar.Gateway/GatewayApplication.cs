using NuevoAvatar.Integracion;
using System.Net;
using NuevoAvatar.Gateway.Seguridad;
using Yarp.ReverseProxy.Forwarder;

namespace NuevoAvatar.Gateway;

public static class GatewayApplication
{
    public static WebApplication Create(string[] args, Action<WebApplicationBuilder>? configurar = null)
    {
        var builder = WebApplication.CreateBuilder(args);
        configurar?.Invoke(builder);
        builder.Services.AddIntegracion();
        var auth = Destino(builder.Configuration, "Autenticacion");
        builder.Services.AddSeguridadGateway(new Uri(auth));
        builder.Services.AddPermisosGateway(new Uri(Destino(builder.Configuration, "Modulo")));
        builder.Services.AddHttpClient("dashboard-bitacora", client => {
            client.BaseAddress = new Uri(Destino(builder.Configuration, "Bitacora"));
            client.Timeout = TimeSpan.FromSeconds(30);
        }).ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
        foreach (var servicio in new[] { "Notificacion", "Notas", "Factura" })
            builder.Services.AddHttpClient("dashboard-" + servicio, client => {
                client.BaseAddress = new Uri(Destino(builder.Configuration, servicio));
                client.Timeout = TimeSpan.FromSeconds(8);
            }).ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
        builder.Services.AddHttpForwarder();
        builder.Services.AddSingleton(new HttpMessageInvoker(new SocketsHttpHandler
        {
            AllowAutoRedirect = false, UseCookies = false, UseProxy = false,
            AutomaticDecompression = DecompressionMethods.None,
            ConnectTimeout = TimeSpan.FromSeconds(5)
        }));
        var app = builder.Build();
        if (!string.IsNullOrWhiteSpace(builder.Configuration["DB_HOST"])) {
            // Gateway no tiene base de negocio propia: comparte la cola de Autenticación.
            var cadenaAuditoria = new Microsoft.Data.SqlClient.SqlConnectionStringBuilder {
                DataSource = builder.Configuration["DB_HOST"] + "," + (builder.Configuration["DB_PORT"] ?? "1433"),
                InitialCatalog = "PrograV_Autenticacion",
                UserID = builder.Configuration["SERVICE_DB_USER_AUTENTICACION"] ?? builder.Configuration["DB_USERNAME"],
                Password = builder.Configuration["SERVICE_DB_PASSWORD_AUTENTICACION"] ?? builder.Configuration["DB_PASSWORD"],
                TrustServerCertificate = true
            };
            app.Services.GetRequiredService<AuditoriaLocal>().Configurar(cadenaAuditoria.ConnectionString, false);
        }
        app.UseRouting();
        app.UseMiddleware<AuditoriaFallosGateway>();
        app.UseWhen(c => c.Request.Path.StartsWithSegments("/gateway"), branch => branch.UseSeguridadGateway());
        app.MapGet("/health", () => Results.Ok(new { servicio = "Gateway", estado = "disponible" }));
        app.MapPost("/gateway/auditoria/interfaz", AuditoriaInterfaz.Registrar)
            .WithMetadata(new AccesoGateway(["ADMINISTRADOR", "PROFESOR", "ESTUDIANTE"]));
        app.MapPost("/gateway/auditoria/reportes/historial/{formato}",
            (HttpContext context, string formato) => AuditoriaInterfaz.RegistrarExportacion(context, "ADM18", formato))
            .WithMetadata(new AccesoGateway(["ADMINISTRADOR", "PROFESOR"], "ADM18"));
        app.MapPost("/gateway/auditoria/reportes/listado/{formato}",
            (HttpContext context, string formato) => AuditoriaInterfaz.RegistrarExportacion(context, "ADM19", formato))
            .WithMetadata(new AccesoGateway(["ADMINISTRADOR"], "ADM19"));
        app.MapGet("/gateway/menu", async (HttpContext context, IHttpClientFactory clientes) => {
            context.Response.Headers.CacheControl = "no-store";
            if (context.Request.Query["vista"] == "dashboard")
            {
                var resultado = await AuditoriaDashboard.Registrar(context, clientes);
                if (resultado is not null) return resultado;
            }
            return Results.Ok(context.Items[PermisosGateway.ClaveMenu]);
        }).WithMetadata(new AccesoGateway(["ADMINISTRADOR", "PROFESOR", "ESTUDIANTE"], ConsultarMenu: true));
        app.MapGet("/gateway/auditoria/bitacoras", ResumenDashboard.ObtenerAuditoria)
            .WithMetadata(new AccesoGateway(["ADMINISTRADOR"], "ADM23"));
        foreach (var ruta in CatalogoRutas.Todas)
        {
            var destino = Destino(builder.Configuration, ruta.Servicio);
            var transformer = new TransformacionRuta(ruta.Externa, ruta.Interna);
            var config = new ForwarderRequestConfig { ActivityTimeout = TimeSpan.FromSeconds(30) };
            var rutaResumen = ruta.Servicio switch {
                "Bitacora" => "/gateway/admin/bitacora",
                "Notificacion" => "/gateway/fin/notificar/historial",
                _ => null
            };
            var acceso = new AccesoGateway(ruta.Roles, ruta.Modulo, RutaResumen: rutaResumen);
            app.MapMethods(ruta.Patron, ruta.Verbos, async (HttpContext context, IHttpForwarder proxy,
                HttpMessageInvoker cliente, IHttpClientFactory clientes) =>
            {
                context.Response.Headers.CacheControl = "no-store";
                if (acceso.EsResumen(context))
                {
                    var resumen = await ResumenDashboard.Obtener(context, clientes, ruta.Servicio);
                    await resumen.ExecuteAsync(context);
                    return;
                }
                if (acceso.EsIndicadorFacturas(context))
                {
                    var indicador = await FacturaDashboard.Obtener(context, clientes);
                    await indicador.ExecuteAsync(context);
                    return;
                }
                context.Items[AuditoriaFallosGateway.ServicioEnviado] = ruta.Servicio;
                var error = await proxy.SendAsync(context, destino, cliente, config, transformer);
                if (error != ForwarderError.None && !context.Response.HasStarted && !context.RequestAborted.IsCancellationRequested)
                {
                    context.Response.Clear();
                    context.Response.StatusCode = 502;
                    context.Response.Headers.CacheControl = "no-store";
                    await context.Response.WriteAsJsonAsync(new { status = 502, error = "Servicio destino no disponible" });
                }
            }).WithMetadata(acceso);
        }
        return app;
    }

    private static string Destino(IConfiguration config, string servicio)
        => ConfiguracionEntorno.Origen(config, servicio.ToUpperInvariant() + "_BASE_URL");
}
