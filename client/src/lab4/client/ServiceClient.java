package lab4.client;
import java.awt.BorderLayout;
import java.awt.Desktop;
import java.net.URI;
import java.net.URLEncoder;
import java.net.http.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.time.Duration;
import javax.swing.*;

public class ServiceClient {
    private static final String BASE = System.getProperty("lab4.baseUrl", "http://localhost:8079/TimeService");
    private static final HttpClient HTTP = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(5)).build();
    public static void main(String[] args) throws Exception {
        if (args.length > 0) { System.out.println(load(args[0])); return; }
        SwingUtilities.invokeLater(ServiceClient::showWindow);
    }
    private static void showWindow() {
        JFrame frame = new JFrame("ЛР4 — настольный клиент веб-сервиса");
        frame.setDefaultCloseOperation(JFrame.EXIT_ON_CLOSE);
        JPanel controls = new JPanel();
        JComboBox<String> operation = new JComboBox<>(new String[]{"Время", "Выражение", "Перевод", "HTML-файл"});
        JTextField value = new JTextField("2+4*7", 18);
        JButton request = new JButton("Запросить");
        JTextArea result = new JTextArea(9, 60);
        result.setEditable(false);
        controls.add(operation); controls.add(value); controls.add(request);
        request.addActionListener(event -> {
            int selected = operation.getSelectedIndex();
            String encoded = URLEncoder.encode(value.getText(), StandardCharsets.UTF_8);
            String path = switch (selected) {
                case 0 -> "/api/time";
                case 1 -> "/api/calculate?expression=" + encoded;
                case 2 -> "/api/translate?word=" + encoded;
                default -> "/api/html";
            };
            request.setEnabled(false);
            new SwingWorker<String, Void>() {
                protected String doInBackground() throws Exception {
                    String body = load(path);
                    if (selected == 3) {
                        var file = Files.createTempFile("lab4-", ".html");
                        Files.writeString(file, body, StandardCharsets.UTF_8);
                        Desktop.getDesktop().browse(file.toUri());
                        return "Полученный HTML открыт в браузере: " + file;
                    }
                    return body;
                }
                protected void done() {
                    try { result.setText(get()); }
                    catch (Exception e) { result.setText("Ошибка: " + e.getMessage()); }
                    finally { request.setEnabled(true); }
                }
            }.execute();
        });
        frame.add(controls, BorderLayout.NORTH); frame.add(new JScrollPane(result), BorderLayout.CENTER);
        frame.pack(); frame.setLocationRelativeTo(null); frame.setVisible(true);
    }
    private static String load(String path) throws Exception {
        var response = HTTP.send(HttpRequest.newBuilder(URI.create(BASE + path))
            .timeout(Duration.ofSeconds(10)).GET().build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        if (response.statusCode() != 200) throw new IllegalArgumentException(response.body());
        return response.body();
    }
}
