package com.example.payment;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

/**
 * Main Spring Boot application class for the Payment Gateway demo.
 *
 * <p>Starts the Spring context and embedded reactive web server.
 *
 * Usage:
 * <pre>
 *   mvn spring-boot:run
 * </pre>
 */
@SpringBootApplication/**
 * PaymentApplication
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PaymentApplication {
    /**
     * Application entrypoint.
     *
     * @param args standard JVM args (can include Spring profiles, e.g. --spring.profiles.active=mock-stripe)
     */
    public static void main(String[] args) {
        SpringApplication.run(PaymentApplication.class, args);
    }
}

