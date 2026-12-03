package com.example.service;

import java.math.BigDecimal;
import java.math.MathContext;
import java.util.Map;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

public final class LabFunctions {
    private static final Pattern NUMBER = Pattern.compile("[+-]?(?:[0-9]+(?:[.][0-9]*)?|[.][0-9]+)");
    private static final Map<String, String> WORDS = Map.of(
        "привет", "hello", "мир", "world", "кот", "cat", "собака", "dog",
        "дом", "house", "вода", "water", "книга", "book", "время", "time");

    private LabFunctions() {}

    // Суммируем слагаемые, внутри каждого сначала считаем умножение и деление.
    public static String calculate(String expression) {
        String input = expression.trim();
        if (input.isEmpty() || input.length() > 500) {
            throw new IllegalArgumentException("Введите выражение длиной от 1 до 500 символов.");
        }
        BigDecimal sum = BigDecimal.ZERO;
        BigDecimal term = null;
        char operation = '+';
        int position = 0;
        while (position < input.length()) {
            while (position < input.length() && Character.isWhitespace(input.charAt(position))) position++;
            Matcher matcher = NUMBER.matcher(input);
            matcher.region(position, input.length());
            if (!matcher.lookingAt()) {
                throw new IllegalArgumentException("Ожидается число на позиции " + (position + 1));
            }
            BigDecimal number = new BigDecimal(matcher.group());
            switch (operation) {
                case '+' -> { if (term != null) sum = sum.add(term); term = number; }
                case '-' -> { sum = sum.add(term); term = number.negate(); }
                case '*' -> term = term.multiply(number);
                case '/' -> term = term.divide(number, MathContext.DECIMAL64);
                default -> throw new IllegalArgumentException("Неизвестная операция.");
            }
            position = matcher.end();
            while (position < input.length() && Character.isWhitespace(input.charAt(position))) position++;
            if (position == input.length()) break;
            operation = input.charAt(position++);
            if ("+-*/".indexOf(operation) < 0 || position == input.length()) {
                throw new IllegalArgumentException("Допустимы числа и операции + - * / без скобок.");
            }
        }
        return sum.add(term).stripTrailingZeros().toPlainString();
    }

    public static String translate(String word) {
        String normalized = word.trim().toLowerCase(Locale.ROOT);
        String direct = WORDS.get(normalized);
        if (direct != null) return direct;
        return WORDS.entrySet().stream().filter(entry -> entry.getValue().equals(normalized))
            .map(Map.Entry::getKey).findFirst().orElse("Слово не найдено");
    }

    public static String html() {
        return "<!DOCTYPE html><html lang='ru'><meta charset='UTF-8'><title>Вариант 3</title>"
            + "<h1>HTML от веб-сервиса</h1><p>Файл сформирован сервером лабораторной 4.</p></html>";
    }
}
