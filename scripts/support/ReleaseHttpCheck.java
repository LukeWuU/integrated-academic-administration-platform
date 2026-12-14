import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyStore;
import java.security.cert.Certificate;
import java.security.cert.CertificateFactory;
import java.time.Duration;
import java.util.List;
import java.util.Locale;
import javax.net.ssl.SSLContext;
import javax.net.ssl.TrustManagerFactory;

/** Loopback deployment smoke check; never disables TLS verification. */
public final class ReleaseHttpCheck {
    private static int total, passed;
    private static void check(String name, boolean ok) {
        total++;
        if (ok) passed++;
        System.out.println((ok ? "[PASS] " : "[FAIL] ") + name);
    }
    private static HttpResponse<String> get(HttpClient client, String base, String path) throws Exception {
        return client.send(HttpRequest.newBuilder(URI.create(base + path)).timeout(Duration.ofSeconds(15)).GET().build(), HttpResponse.BodyHandlers.ofString());
    }
    private static String header(HttpResponse<?> response, String name) {
        return response.headers().firstValue(name).orElse("");
    }
    public static void main(String[] args) {
        try {
            if (args.length > 1) throw new IllegalArgumentException("Provide zero arguments for HTTP or one local certificate path for HTTPS.");
            boolean tls = args.length == 1;
            String base = tls ? "https://127.0.0.1:8443" : "http://127.0.0.1:8080";
            HttpClient.Builder builder = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).followRedirects(HttpClient.Redirect.NEVER);
            if (tls) {
                Certificate cert;
                try (InputStream input = Files.newInputStream(Path.of(args[0]))) {
                    cert = CertificateFactory.getInstance("X.509").generateCertificate(input);
                }
                KeyStore trust = KeyStore.getInstance(KeyStore.getDefaultType());
                trust.load(null, null);
                trust.setCertificateEntry("local-demo", cert);
                TrustManagerFactory factory = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm());
                factory.init(trust);
                SSLContext context = SSLContext.getInstance("TLS");
                context.init(null, factory.getTrustManagers(), null);
                builder.sslContext(context);
            }
            HttpClient client = builder.build();
            String app = "/student-information-management-system";
            HttpResponse<String> login = get(client, base, app + "/login");
            check("Login HTTP 200", login.statusCode() == 200);
            check("Normal CAPTCHA field present", login.body().contains("name=\"captcha\""));
            check("No-store login", header(login,"Cache-Control").contains("no-store"));
            check("nosniff", header(login,"X-Content-Type-Options").equalsIgnoreCase("nosniff"));
            check("DENY framing", header(login,"X-Frame-Options").equalsIgnoreCase("DENY"));
            check("Referrer policy", header(login,"Referrer-Policy").equalsIgnoreCase("no-referrer"));
            check("CSP present", !header(login,"Content-Security-Policy").isBlank());
            String session = login.headers().allValues("Set-Cookie").stream().filter(s -> s.startsWith("JSESSIONID=")).findFirst().orElse("").toLowerCase(Locale.ROOT);
            check("Session HttpOnly", session.matches("(?s).*;\\s*httponly(?:;|$).*"));
            check("Session SameSite=Lax", session.matches("(?s).*;\\s*samesite=lax(?:;|$).*"));
            if (tls) {
                check("Trusted TLS handshake", login.sslSession().map(s -> List.of("TLSv1.2","TLSv1.3").contains(s.getProtocol())).orElse(false));
                check("Session Secure", session.matches("(?s).*;\\s*secure(?:;|$).*"));
                check("HSTS", header(login,"Strict-Transport-Security").contains("max-age="));
            }
            for (String path : List.of("/", "/docs/", "/examples/", "/manager/html", "/host-manager/html")) {
                check("Default application unavailable: " + path, get(client,base,path).statusCode() == 404);
            }
            System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%n", total, passed, total-passed);
            System.out.println("RELEASE HTTP CHECK: " + (total == passed ? "PASS" : "FAIL"));
            if (total != passed) System.exit(1);
        } catch (Exception e) {
            System.err.println("[ERROR] Release HTTP check stopped: " + e.getClass().getSimpleName());
            System.exit(1);
        }
    }
}
