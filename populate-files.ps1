# populate-files.ps1
# Run from project root. Creates Java sources and resources for the Payment Gateway example.

$root = Get-Location
Write-Host "Project root: $root"

function Write-TextFile($relPath, $content) {
    $full = Join-Path $root $relPath
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $content | Out-File -FilePath $full -Encoding UTF8 -Force
    Write-Host "Wrote $relPath"
}

# PaymentApplication
Write-TextFile "src/main/java/com/example/payment/PaymentApplication.java" @'
package com.example.payment;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class PaymentApplication {
    public static void main(String[] args) {
        SpringApplication.run(PaymentApplication.class, args);
    }
}
'@

# model/PaymentRequest.java
Write-TextFile "src/main/java/com/example/payment/model/PaymentRequest.java" @'
package com.example.payment.model;

import lombok.Data;
import java.math.BigDecimal;
import java.util.Map;

@Data
public class PaymentRequest {
    private String gatewayId;
    private GatewayOperation operation;
    private BigDecimal amount;
    private String currency;
    private Map<String,String> paymentMethod;
    private String idempotencyKey;
    private boolean async;
    private Map<String,String> metadata;
}
'@

# model/PaymentResponse.java
Write-TextFile "src/main/java/com/example/payment/model/PaymentResponse.java" @'
package com.example.payment.model;

import lombok.Data;
import java.math.BigDecimal;

@Data
public class PaymentResponse {
    private boolean success;
    private String transactionId;
    private String gatewayTxnId;
    private String status;
    private BigDecimal amount;
    private String errorCode;
    private String errorMessage;

    public static PaymentResponse success(String gatewayTxnId, String status, java.math.BigDecimal amount) {
        PaymentResponse r = new PaymentResponse();
        r.success = true; r.gatewayTxnId = gatewayTxnId; r.status = status; r.amount = amount;
        return r;
    }
    public static PaymentResponse failed(String message) {
        PaymentResponse r = new PaymentResponse(); r.success = false; r.errorMessage = message; return r;
    }
}
'@

# model/GatewayOperation.java
Write-TextFile "src/main/java/com/example/payment/model/GatewayOperation.java" @'
package com.example.payment.model;

public enum GatewayOperation {
    AUTH, CAPTURE, SALE, REFUND, VOID, TOKENIZE
}
'@

# entity/Transaction.java
Write-TextFile "src/main/java/com/example/payment/entity/Transaction.java" @'
package com.example.payment.entity;

import lombok.Data;

import javax.persistence.*;
import java.math.BigDecimal;
import java.time.Instant;

@Entity
@Table(name = "payment_transactions")
@Data
public class Transaction {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(unique = true, nullable = false)
    private String transactionId;

    private String gatewayId;
    private String gatewayTxnId;
    private String status;
    private BigDecimal amount;
    private String currency;

    @Lob
    private String gatewayResponse;

    private Instant createdAt;
    private Instant updatedAt;

    @PrePersist
    public void prePersist() {
        createdAt = Instant.now();
        updatedAt = createdAt;
    }
    @PreUpdate
    public void preUpdate() {
        updatedAt = Instant.now();
    }
}
'@

# repository/TransactionRepository.java
Write-TextFile "src/main/java/com/example/payment/repository/TransactionRepository.java" @'
package com.example.payment.repository;

import com.example.payment.entity.Transaction;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface TransactionRepository extends JpaRepository<Transaction, Long> {
    Optional<Transaction> findByTransactionId(String txId);
    Optional<Transaction> findByGatewayTxnId(String gatewayTxnId);
}
'@

# gateway/PaymentGateway.java
Write-TextFile "src/main/java/com/example/payment/gateway/PaymentGateway.java" @'
package com.example.payment.gateway;

import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.model.GatewayOperation;

public interface PaymentGateway {
    String gatewayId();
    boolean supports(GatewayOperation operation);
    PaymentResponse authorize(PaymentRequest request);
    PaymentResponse capture(PaymentRequest request);
    PaymentResponse sale(PaymentRequest request);
    PaymentResponse refund(PaymentRequest request);
    PaymentResponse voidPayment(PaymentRequest request);
    PaymentResponse tokenize(PaymentRequest request);
}
'@

# gateway/GatewayRegistry.java
Write-TextFile "src/main/java/com/example/payment/gateway/GatewayRegistry.java" @'
package com.example.payment.gateway;

import org.springframework.stereotype.Component;

import java.util.Map;

@Component
public class GatewayRegistry {
    private final Map<String, PaymentGateway> registry;

    public GatewayRegistry(Map<String, PaymentGateway> gateways) {
        this.registry = Map.copyOf(gateways);
    }

    public PaymentGateway get(String gatewayId) {
        var gw = registry.get(gatewayId);
        if (gw == null) throw new RuntimeException("Gateway not found: " + gatewayId);
        return gw;
    }
}
'@

# client/StripeClient.java
Write-TextFile "src/main/java/com/example/payment/client/StripeClient.java" @'
package com.example.payment.client;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpHeaders;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.core.publisher.Mono;
import java.util.Map;

@Component
public class StripeClient {
    private final WebClient webClient;
    private final String apiKey;

    public StripeClient(@Value("${payment.gateways.stripe.base-url}") String baseUrl,
                        @Value("${payment.gateways.stripe.api-key}") String apiKey,
                        WebClient.Builder builder) {
        this.apiKey = apiKey;
        this.webClient = builder.baseUrl(baseUrl).build();
    }

    public Mono<Map> createPaymentIntent(Map<String,Object> payload) {
        return webClient.post()
                .uri("/v1/payment_intents")
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + apiKey)
                .bodyValue(payload)
                .retrieve()
                .bodyToMono(Map.class);
    }

    public Mono<Map> capture(String paymentIntentId) {
        return webClient.post()
                .uri("/v1/payment_intents/{id}/capture", paymentIntentId)
                .header(HttpHeaders.AUTHORIZATION, "Bearer " + apiKey)
                .retrieve()
                .bodyToMono(Map.class);
    }
}
'@

# client/PayPalClient.java
Write-TextFile "src/main/java/com/example/payment/client/PayPalClient.java" @'
package com.example.payment.client;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.reactive.function.client.WebClient;
import reactor.core.publisher.Mono;
import java.util.Map;

@Component
public class PayPalClient {
    private final WebClient webClient;
    private final String clientId;
    private final String clientSecret;

    public PayPalClient(@Value("${payment.gateways.paypal.base-url}") String baseUrl,
                        @Value("${payment.gateways.paypal.client-id}") String clientId,
                        @Value("${payment.gateways.paypal.client-secret}") String clientSecret,
                        WebClient.Builder builder) {
        this.clientId = clientId;
        this.clientSecret = clientSecret;
        this.webClient = builder.baseUrl(baseUrl).build();
    }

    public Mono<Map> createOrder(Map<String,Object> payload, String accessToken) {
        return webClient.post()
                .uri("/v2/checkout/orders")
                .header("Authorization", "Bearer " + accessToken)
                .contentType(MediaType.APPLICATION_JSON)
                .bodyValue(payload)
                .retrieve()
                .bodyToMono(Map.class);
    }

    public Mono<Map> captureOrder(String orderId, String accessToken) {
        return webClient.post()
                .uri("/v2/checkout/orders/{id}/capture", orderId)
                .header("Authorization", "Bearer " + accessToken)
                .retrieve()
                .bodyToMono(Map.class);
    }

    public Mono<Map> getAccessToken() {
        return webClient.post()
                .uri("/v1/oauth2/token")
                .bodyValue("grant_type=client_credentials")
                .retrieve()
                .bodyToMono(Map.class);
    }
}
'@

# gateway/StripeGateway.java
Write-TextFile "src/main/java/com/example/payment/gateway/StripeGateway.java" @'
package com.example.payment.gateway;

import com.example.payment.client.StripeClient;
import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.model.GatewayOperation;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import org.springframework.stereotype.Component;
import reactor.core.publisher.Mono;

@Component
public class StripeGateway implements PaymentGateway {
    private final StripeClient client;
    public StripeGateway(StripeClient client) { this.client = client; }

    @Override public String gatewayId() { return "stripe"; }
    @Override public boolean supports(GatewayOperation operation) { return true; }

    @Override
    @CircuitBreaker(name="stripe", fallbackMethod="fallback")
    @Retry(name="stripe")
    public PaymentResponse authorize(PaymentRequest request) {
        try {
            Mono result = client.createPaymentIntent(java.util.Map.of(
                    "amount", request.getAmount().multiply(new java.math.BigDecimal(100)).intValue(),
                    "currency", request.getCurrency(),
                    "payment_method_types[]", "card"
            ));
            java.util.Map body = (java.util.Map) result.block();
            String id = (String) (body != null ? body.get("id") : "stripe_txn_mock");
            return PaymentResponse.success(id, "AUTHORIZED", request.getAmount());
        } catch (Exception e) {
            return PaymentResponse.failed(e.getMessage());
        }
    }

    @Override
    public PaymentResponse capture(PaymentRequest request) {
        try {
            Mono result = client.capture(request.getGatewayTxnId());
            java.util.Map body = (java.util.Map) result.block();
            return PaymentResponse.success((String)body.get("id"), "CAPTURED", request.getAmount());
        } catch (Exception e) {
            return PaymentResponse.failed(e.getMessage());
        }
    }

    @Override public PaymentResponse sale(PaymentRequest request) { return authorize(request); }
    @Override public PaymentResponse refund(PaymentRequest request) { return PaymentResponse.failed("Not implemented"); }
    @Override public PaymentResponse voidPayment(PaymentRequest request) { return PaymentResponse.failed("Not implemented"); }
    @Override public PaymentResponse tokenize(PaymentRequest request) { return PaymentResponse.failed("Not implemented"); }

    private PaymentResponse fallback(PaymentRequest req, Throwable t) {
        return PaymentResponse.failed("Stripe gateway unavailable: " + t.getMessage());
    }
}
'@

# gateway/PayPalGateway.java
Write-TextFile "src/main/java/com/example/payment/gateway/PayPalGateway.java" @'
package com.example.payment.gateway;

import com.example.payment.client.PayPalClient;
import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.model.GatewayOperation;
import io.github.resilience4j.circuitbreaker.annotation.CircuitBreaker;
import io.github.resilience4j.retry.annotation.Retry;
import org.springframework.stereotype.Component;
import reactor.core.publisher.Mono;

@Component
public class PayPalGateway implements PaymentGateway {
    private final PayPalClient client;
    public PayPalGateway(PayPalClient client) { this.client = client; }

    @Override public String gatewayId() { return "paypal"; }
    @Override public boolean supports(GatewayOperation operation) { return true; }

    @Override
    @CircuitBreaker(name="paypal", fallbackMethod="fallback")
    @Retry(name="paypal")
    public PaymentResponse authorize(PaymentRequest request) {
        try {
            Mono tokenMono = client.getAccessToken();
            java.util.Map tok = (java.util.Map) tokenMono.block();
            String accessToken = tok != null && tok.containsKey("access_token") ? (String)tok.get("access_token") : "mock-token";
            Mono order = client.createOrder(java.util.Map.of("intent","CAPTURE"), accessToken);
            java.util.Map ord = (java.util.Map) order.block();
            String id = ord != null ? (String) ord.get("id") : "paypal_order_mock";
            return PaymentResponse.success(id, "AUTHORIZED", request.getAmount());
        } catch (Exception e) {
            return PaymentResponse.failed(e.getMessage());
        }
    }

    @Override public PaymentResponse capture(PaymentRequest request) {
        return PaymentResponse.success("paypal_capture_mock","CAPTURED", request.getAmount());
    }
    @Override public PaymentResponse sale(PaymentRequest request) { return authorize(request); }
    @Override public PaymentResponse refund(PaymentRequest request) { return PaymentResponse.failed("Not implemented"); }
    @Override public PaymentResponse voidPayment(PaymentRequest request) { return PaymentResponse.failed("Not implemented"); }
    @Override public PaymentResponse tokenize(PaymentRequest request) { return PaymentResponse.failed("Not implemented"); }

    private PaymentResponse fallback(PaymentRequest req, Throwable t) {
        return PaymentResponse.failed("PayPal gateway unavailable: " + t.getMessage());
    }
}
'@

# service/IdempotencyService.java
Write-TextFile "src/main/java/com/example/payment/service/IdempotencyService.java" @'
package com.example.payment.service;

import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import org.springframework.data.redis.core.RedisTemplate;
import org.springframework.stereotype.Service;

import java.util.concurrent.TimeUnit;

@Service
public class IdempotencyService {
    private final RedisTemplate<String, Object> redisTemplate;
    private static final long TTL = 24 * 60 * 60;

    public IdempotencyService(RedisTemplate<String, Object> redisTemplate) {
        this.redisTemplate = redisTemplate;
    }

    public boolean tryRegister(String key, PaymentRequest req) {
        if (key == null || key.isEmpty()) return true;
        Boolean b = redisTemplate.opsForValue().setIfAbsent(key, req);
        if (Boolean.TRUE.equals(b)) {
            redisTemplate.expire(key, TTL, TimeUnit.SECONDS);
            return true;
        }
        return false;
    }

    public void storeResponse(String key, PaymentResponse resp) {
        if (key == null) return;
        redisTemplate.opsForValue().set(key + ":response", resp, TTL, TimeUnit.SECONDS);
    }

    public PaymentResponse getResponse(String key) {
        if (key == null) return null;
        Object o = redisTemplate.opsForValue().get(key + ":response");
        return o instanceof PaymentResponse ? (PaymentResponse)o : null;
    }
}
'@

# service/PaymentService.java
Write-TextFile "src/main/java/com/example/payment/service/PaymentService.java" @'
package com.example.payment.service;

import com.example.payment.entity.Transaction;
import com.example.payment.gateway.GatewayRegistry;
import com.example.payment.gateway.PaymentGateway;
import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.repository.TransactionRepository;
import org.springframework.stereotype.Service;

import java.util.UUID;

@Service
public class PaymentService {
    private final GatewayRegistry registry;
    private final TransactionRepository txRepo;
    private final IdempotencyService idempotencyService;

    public PaymentService(GatewayRegistry registry, TransactionRepository txRepo, IdempotencyService idempotencyService) {
        this.registry = registry;
        this.txRepo = txRepo;
        this.idempotencyService = idempotencyService;
    }

    public PaymentResponse process(PaymentRequest request) {
        if (request.getIdempotencyKey() != null) {
            if (!idempotencyService.tryRegister(request.getIdempotencyKey(), request)) {
                PaymentResponse stored = idempotencyService.getResponse(request.getIdempotencyKey());
                if (stored != null) return stored;
                return PaymentResponse.failed("Duplicate idempotent request");
            }
        }

        String txId = "txn-" + UUID.randomUUID();
        Transaction txn = new Transaction();
        txn.setTransactionId(txId);
        txn.setGatewayId(request.getGatewayId());
        txn.setAmount(request.getAmount());
        txn.setCurrency(request.getCurrency());
        txn.setStatus("INIT");
        txRepo.save(txn);

        PaymentGateway gw = registry.get(request.getGatewayId());
        PaymentResponse resp;
        switch (request.getOperation()) {
            case AUTH: resp = gw.authorize(request); break;
            case CAPTURE: resp = gw.capture(request); break;
            case SALE: resp = gw.sale(request); break;
            case REFUND: resp = gw.refund(request); break;
            case VOID: resp = gw.voidPayment(request); break;
            case TOKENIZE: resp = gw.tokenize(request); break;
            default: resp = PaymentResponse.failed("Unsupported operation");
        }

        resp.setTransactionId(txId);
        txn.setGatewayTxnId(resp.getGatewayTxnId());
        txn.setStatus(resp.getStatus());
        txn.setGatewayResponse(resp.getErrorMessage() != null ? resp.getErrorMessage() : resp.getGatewayTxnId());
        txRepo.save(txn);
        idempotencyService.storeResponse(request.getIdempotencyKey(), resp);
        return resp;
    }
}
'@

# controller/PaymentController.java
Write-TextFile "src/main/java/com/example/payment/controller/PaymentController.java" @'
package com.example.payment.controller;

import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.service.PaymentServiceWorking;
import io.swagger.v3.oas.annotations.Operation;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/payments")
public class PaymentController {
    private final PaymentService paymentService;
    public PaymentController(PaymentService paymentService) { this.paymentService = paymentService; }

    @Operation(summary = "Create a payment (auth/capture/sale/refund)")
    @PostMapping
    public ResponseEntity<PaymentResponse> create(@RequestBody PaymentRequest request) {
        PaymentResponse resp = paymentService.process(request);
        if ("ACCEPTED".equals(resp.getStatus())) return ResponseEntity.accepted().body(resp);
        if (!resp.isSuccess()) return ResponseEntity.status(503).body(resp);
        return ResponseEntity.ok(resp);
    }
}
'@

# config/RedisConfig.java
Write-TextFile "src/main/java/com/example/payment/config/RedisConfig.java" @'
package com.example.payment.config;

import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.data.redis.connection.lettuce.LettuceConnectionFactory;
import org.springframework.data.redis.core.RedisTemplate;

@Configuration
public class RedisConfig {
    @Bean
    public LettuceConnectionFactory redisConnectionFactory() {
        return new LettuceConnectionFactory();
    }

    @Bean
    public RedisTemplate<String, Object> redisTemplate() {
        RedisTemplate<String, Object> template = new RedisTemplate<>();
        template.setConnectionFactory(redisConnectionFactory());
        return template;
    }
}
'@

# resources/application.yml (if not present)
if (-not (Test-Path (Join-Path $root "src/main/resources/application.yml"))) {
    Write-TextFile "src/main/resources/application.yml" @'
server:
  port: 8080

spring:
  datasource:
    url: jdbc:postgresql://localhost:5432/payments
    username: payments
    password: payments
  jpa:
    hibernate:
      ddl-auto: update
  redis:
    host: localhost
    port: 6379

payment:
  gateways:
    stripe:
      api-key: sk_test_xxx
      base-url: https://api.stripe.com
    paypal:
      client-id: your-client-id
      client-secret: your-secret
      base-url: https://api.sandbox.paypal.com
'@
}

Write-Host "All files created. You can now open the project in your IDE."
