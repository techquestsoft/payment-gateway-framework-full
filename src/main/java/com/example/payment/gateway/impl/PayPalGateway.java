package com.example.payment.gateway.impl;

import com.example.payment.gateway.PaymentGateway;
import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import io.github.resilience4j.reactor.circuitbreaker.operator.CircuitBreakerOperator;
import io.github.resilience4j.circuitbreaker.CircuitBreakerRegistry;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.core.publisher.Mono;
import reactor.util.retry.Retry;

import java.time.Duration;

@Component/**
 * PayPalGateway
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PayPalGateway implements PaymentGateway {
    private static final Logger logger = LoggerFactory.getLogger(PayPalGateway.class);

    private final WebClient webClient;
    private final io.github.resilience4j.circuitbreaker.CircuitBreaker circuitBreaker;

    /**
     * PayPalGateway - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public PayPalGateway(WebClient.Builder webClientBuilder,
                         CircuitBreakerRegistry cbRegistry,
                         @Value("${gateways.paypal.base-url:https://api.sandbox.paypal.com}") String baseUrl) {
        this.webClient = webClientBuilder.baseUrl(baseUrl).build();
        this.circuitBreaker = cbRegistry.circuitBreaker("paypal-gateway");
    }

    @Override
    /**
     * gatewayId - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public String gatewayId() {
        return "paypal";
    }

    @Override
    /**
     * execute - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<PaymentResponse> execute(PaymentRequest request) {
        // Stub: simulate a call to PayPal; replace with real OAuth + capture flow
        return webClient.get()
                .uri("/v1/validate") // placeholder; no-op endpoint for demo
                .exchangeToMono(resp -> {
                    if (resp.statusCode().is2xxSuccessful()) {
                        return resp.bodyToMono(String.class).map(body -> PaymentResponse.success("paypal_txn_demo_" + System.currentTimeMillis(), request.getAmount()));
                    } else {
                        return resp.bodyToMono(String.class).defaultIfEmpty("").map(body -> PaymentResponse.failed("PayPal:" + resp.statusCode() + ":" + body));
                    }
                })
                .timeout(Duration.ofSeconds(10))
                .transformDeferred(CircuitBreakerOperator.of(circuitBreaker))
                .retryWhen(Retry.backoff(2, Duration.ofMillis(250)))
                .onErrorResume(ex -> {
                    logger.warn("PayPal error: {}", ex.toString());
                    return Mono.just(PaymentResponse.failed("PayPal error: " + ex.getMessage()));
                });
    }
}

