package websocket.chat;

import com.example.service.LabFunctions;
import com.example.service.TimeResource;
import java.io.IOException;
import java.util.Set;
import java.util.concurrent.CopyOnWriteArraySet;
import java.util.concurrent.atomic.AtomicInteger;
import javax.websocket.OnOpen;
import javax.websocket.OnClose;
import javax.websocket.OnError;
import javax.websocket.OnMessage;
import javax.websocket.Session;
import javax.websocket.server.ServerEndpoint;

@ServerEndpoint("/websocket/chat")
public class ChatAnnotation {
    private static final AtomicInteger IDS = new AtomicInteger();
    private static final Set<ChatAnnotation> CONNECTIONS = new CopyOnWriteArraySet<>();
    private final String nickname = "Guest" + IDS.getAndIncrement();
    private Session session;

    @OnOpen
    public void start(Session session) {
        this.session = session;
        CONNECTIONS.add(this);
        broadcast("* " + nickname + " joined");
    }

    @OnClose
    public void end() {
        CONNECTIONS.remove(this);
        broadcast("* " + nickname + " disconnected");
    }

    @OnError
    public void error(Throwable error) {
        System.err.println("WebSocket " + nickname + ": " + error);
        CONNECTIONS.remove(this);
        try { session.close(); } catch (IOException ignored) { }
    }

    @OnMessage
    public void incoming(String message) {
        String command = message.trim();
        try {
            if (command.equalsIgnoreCase("time")) {
                broadcast(new TimeResource().getCurrentTime());
            } else if (command.equalsIgnoreCase("dol")) {
                broadcast("2.86 (учебный фиксированный курс из методички)");
            } else if (command.equalsIgnoreCase("eu")) {
                broadcast("3.26 (учебный фиксированный курс из методички)");
            } else if (command.startsWith("calc ")) {
                broadcast("Результат: " + LabFunctions.calculate(command.substring(5)));
            } else if (command.startsWith("translate ")) {
                broadcast("Перевод: " + LabFunctions.translate(command.substring(10)));
            } else if (command.equalsIgnoreCase("html")) {
                // Файл получает только запросивший клиент, остальные продолжают чат.
                send("HTML_FILE:" + LabFunctions.html());
            } else {
                broadcast(nickname + ": " + message);
            }
        } catch (IllegalArgumentException | ArithmeticException e) {
            send("Ошибка: " + e.getMessage());
        }
    }

    private void send(String message) {
        try {
            synchronized (this) {
                if (session.isOpen()) session.getBasicRemote().sendText(message);
            }
        } catch (IOException | IllegalStateException e) {
            CONNECTIONS.remove(this);
            try { session.close(); } catch (IOException ignored) { }
        }
    }

    private static void broadcast(String message) {
        for (ChatAnnotation client : CONNECTIONS) client.send(message);
    }
}
