import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.URI;
import java.net.ProxySelector;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.*;

/** Bounded local-only HTTP measurements and a two-request duplicate creation race. */
public final class LocalLoadCheck {
    private static final String BASE = "http://127.0.0.1:18080/student-information-management-system";
    private static final HttpClient CLIENT = HttpClient.newBuilder()
            .proxy(ProxySelector.of(null)).connectTimeout(Duration.ofSeconds(10)).followRedirects(HttpClient.Redirect.NEVER)
            .version(HttpClient.Version.HTTP_1_1).build();
    private record Sample(double ms, boolean ok) { }
    private static boolean validCookie(String cookie) {
        return cookie != null && cookie.matches("JSESSIONID=[A-Za-z0-9._-]+");
    }
    private static String causeTypes(Throwable error) {
        StringBuilder result = new StringBuilder();
        for (int depth = 0; error != null && depth < 8; depth++, error = error.getCause()) {
            if (depth > 0) result.append(" -> ");
            result.append(error.getClass().getName());
        }
        return result.toString();
    }
    private static String readInput(BufferedReader input, String field) throws Exception {
        String line = input.readLine();
        if (line != null && line.startsWith("\uFEFF")) line = line.substring(1);
        if (line == null || line.isEmpty() || !line.chars().allMatch(c -> c >= 32 && c <= 126)) {
            System.out.println("[ERROR] Invalid helper input: " + field);
            throw new IllegalArgumentException("Invalid input.");
        }
        return line;
    }
    private static String readCookie(BufferedReader input, String field) throws Exception {
        String cookie = readInput(input, field);
        if (!validCookie(cookie)) {
            System.out.println("[ERROR] Invalid helper input: " + field);
            throw new IllegalArgumentException("Invalid session fixture.");
        }
        return cookie;
    }
    private static HttpRequest.Builder request(String cookie) {
        if (!validCookie(cookie))
            throw new IllegalArgumentException("Session fixture missing.");
        return HttpRequest.newBuilder(URI.create(BASE + "/students"))
                .timeout(Duration.ofSeconds(30)).header("Cookie", cookie);
    }
    private static Sample read(String cookie, int role) {
        long start = System.nanoTime();
        try {
            var r = CLIENT.send(request(cookie).GET().build(), HttpResponse.BodyHandlers.ofString());
            String b = r.body();
            boolean ok = r.statusCode() == 200 && b.contains("id=\"student-panel\"")
                    && b.contains("data-student-id=\"S20240001\"");
            if (role == 0) ok &= b.contains("data-student-id=\"S20240004\"");
            if (role == 1) ok &= b.contains("data-student-id=\"S20240002\"") && !b.contains("data-student-id=\"S20240003\"");
            if (role == 2) ok &= !b.contains("data-student-id=\"S20240002\"");
            return new Sample((System.nanoTime()-start)/1e6, ok);
        } catch (Exception e) {
            System.out.println("[ERROR] Read worker cause: " + causeTypes(e));
            return new Sample((System.nanoTime()-start)/1e6, false);
        }
    }
    private static boolean load(String[] cookies, int workers, int count, double limit) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(workers);
        CountDownLatch ready = new CountDownLatch(workers), start = new CountDownLatch(1);
        List<Future<List<Sample>>> futures = new ArrayList<>();
        try {
            for (int i=0;i<workers;i++) {
                final int worker=i;
                futures.add(pool.submit(() -> {
                    ready.countDown(); start.await();
                    List<Sample> samples = new ArrayList<>();
                    for (int j=worker;j<count;j+=workers) {
                        int role=j%cookies.length;
                        samples.add(read(cookies[role],role));
                    }
                    return samples;
                }));
            }
            if (!ready.await(10, TimeUnit.SECONDS)) throw new IllegalStateException("Workers not ready.");
            long begin=System.nanoTime(); start.countDown();
            List<Sample> all=new ArrayList<>();
            for (var future:futures) all.addAll(future.get(180, TimeUnit.SECONDS));
            double elapsed=(System.nanoTime()-begin)/1e9;
            double[] times=all.stream().mapToDouble(Sample::ms).sorted().toArray();
            long failed=all.stream().filter(s->!s.ok()).count();
            double p95=times[(int)Math.ceil(times.length*.95)-1];
            double p50=times[(int)Math.ceil(times.length*.50)-1];
            System.out.printf(Locale.ROOT,"LOAD workers=%d requests=%d errors=%d mean_ms=%.2f p50_ms=%.2f p95_ms=%.2f max_ms=%.2f requests_per_second=%.2f limit_ms=%.0f%n",
                    workers,all.size(),failed,Arrays.stream(times).average().orElse(0),p50,p95,times[times.length-1],count/elapsed,limit);
            return all.size()==count && failed==0 && p95<=limit;
        } finally { start.countDown(); pool.shutdownNow(); }
    }
    private static int post(String cookie,String form) throws Exception {
        if (form==null || form.length()>4000) throw new IllegalArgumentException("Invalid fixture form.");
        return CLIENT.send(request(cookie).header("Content-Type","application/x-www-form-urlencoded")
                .POST(HttpRequest.BodyPublishers.ofString(form)).build(), HttpResponse.BodyHandlers.discarding()).statusCode();
    }
    private static boolean race(BufferedReader input) throws Exception {
        String c1=readCookie(input,"race session 1"), b1=readInput(input,"race form 1");
        String c2=readCookie(input,"race session 2"), b2=readInput(input,"race form 2");
        if (c1.equals(c2) || b1.length()>4000 || b2.length()>4000)
            throw new IllegalArgumentException("Invalid race fixture."); 
        System.out.println("[PASS] Race helper input validated.");
        ExecutorService pool=Executors.newFixedThreadPool(2);
        CountDownLatch ready=new CountDownLatch(2), go=new CountDownLatch(1);
        try {
            Future<Integer> a=pool.submit(()->{ready.countDown(); go.await(); return post(c1,b1);});
            Future<Integer> b=pool.submit(()->{ready.countDown(); go.await(); return post(c2,b2);});
            if(!ready.await(10,TimeUnit.SECONDS)) throw new IllegalStateException("Workers not ready.");
            go.countDown();
            int[] statuses = new int[2];
            boolean completed = true;
            List<Future<Integer>> tasks = List.of(a,b);
            for (int i=0;i<tasks.size();i++) {
                try {
                    statuses[i] = tasks.get(i).get(40,TimeUnit.SECONDS);
                    System.out.println("[INFO] Race worker "+(i+1)+" HTTP status: "+statuses[i]);
                } catch (ExecutionException | TimeoutException ex) {
                    completed = false;
                    System.out.println("[ERROR] Race worker "+(i+1)+" cause: "+causeTypes(ex));
                }
            }
            if (!completed) return false;
            Arrays.sort(statuses);
            System.out.println("RACE HTTP statuses: "+statuses[0]+", "+statuses[1]);
            return statuses[0]==302 && statuses[1]==409;
        } finally { go.countDown(); pool.shutdownNow(); }
    }
    public static void main(String[] args) {
        try {
            if(args.length!=2 || !BASE.equals(args[0])) throw new IllegalArgumentException("Local isolated server required.");
            BufferedReader input=new BufferedReader(new InputStreamReader(System.in,StandardCharsets.UTF_8));
            boolean ok;
            if("race".equals(args[1])) ok=race(input);
            else if("load".equals(args[1])) {
                String[] cookies={readCookie(input,"load session 1"),readCookie(input,"load session 2"),readCookie(input,"load session 3")};
                for(int i=0;i<9;i++) if(!read(cookies[i%3],i%3).ok()) throw new IllegalStateException("Warm-up failed.");
                ok=load(cookies,1,30,3000);
                ok=load(cookies,5,50,5000)&&ok;
                ok=load(cookies,10,100,10000)&&ok;
            } else throw new IllegalArgumentException("Unknown mode.");
            System.out.println("LOCAL HTTP CHECK: "+(ok?"PASS":"FAIL"));
            if(!ok) System.exit(1);
        } catch(Exception e) {
            System.out.println("[ERROR] Local HTTP check stopped: "+causeTypes(e));
            System.exit(1);
        }
    }
}
