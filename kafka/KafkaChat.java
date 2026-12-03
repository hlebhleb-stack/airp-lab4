import java.time.Duration;
import java.util.Collection;
import java.util.List;
import java.util.Properties;
import java.util.Scanner;
import java.nio.charset.StandardCharsets;
import org.apache.kafka.clients.consumer.*;
import org.apache.kafka.clients.producer.*;
import org.apache.kafka.common.TopicPartition;

public class KafkaChat {
    public static void main(String[] args) throws Exception {
        if (args.length < 2) throw new IllegalArgumentException("producer|consumer имя [три брокера] [group]");
        String servers = args.length > 2 ? args[2] : "localhost:9092,localhost:9094,localhost:9096";
        if (servers.split(",").length != 3) throw new IllegalArgumentException("Укажите три адреса брокеров.");
        Properties config = new Properties();
        config.put("bootstrap.servers", servers);
        config.put("client.id", args[1]);
        if (args[0].equals("producer")) {
            config.put("key.serializer", "org.apache.kafka.common.serialization.StringSerializer");
            config.put("value.serializer", "org.apache.kafka.common.serialization.StringSerializer");
            config.put("acks", "all");
            try (KafkaProducer<String, String> producer = new KafkaProducer<>(config);
                 Scanner input = new Scanner(System.in, StandardCharsets.UTF_8)) {
                System.out.println("Введите сообщение. /quit — выход.");
                int messageIndex = 0;
                while (input.hasNextLine()) {
                    String text = input.nextLine();
                    if (text.equals("/quit")) break;
                    var record = new ProducerRecord<String, String>("lab4-chat", messageIndex++ % 6, null, args[1] + ": " + text);
                    var result = producer.send(record).get();
                    System.out.println("Отправлено: partition=" + result.partition() + ", offset=" + result.offset());
                }
            }
        } else if (args[0].equals("consumer")) {
            config.put("group.id", args.length > 3 ? args[3] : "lab4-group");
            config.put("key.deserializer", "org.apache.kafka.common.serialization.StringDeserializer");
            config.put("value.deserializer", "org.apache.kafka.common.serialization.StringDeserializer");
            config.put("auto.offset.reset", "earliest");
            config.put("session.timeout.ms", "10000");
            config.put("heartbeat.interval.ms", "3000");
            config.put("enable.auto.commit", "false");
            try (KafkaConsumer<String, String> consumer = new KafkaConsumer<>(config)) {
                consumer.subscribe(List.of("lab4-chat"), new ConsumerRebalanceListener() {
                    public void onPartitionsRevoked(Collection<TopicPartition> partitions) {
                        System.out.println("ОТОЗВАНЫ: " + partitions);
                    }
                    public void onPartitionsAssigned(Collection<TopicPartition> partitions) {
                        System.out.println("НАЗНАЧЕНЫ: " + partitions);
                    }
                });
                System.out.println("Потребитель " + args[1] + ". Для краша завершите процесс.");
                while (true) {
                    var records = consumer.poll(Duration.ofSeconds(1));
                    for (var record : records) {
                        System.out.println("[partition=" + record.partition() + ", offset=" + record.offset() + "] " + record.value());
                    }
                    if (!records.isEmpty()) consumer.commitSync();
                }
            }
        } else throw new IllegalArgumentException("Роль должна быть producer или consumer.");
    }
}
