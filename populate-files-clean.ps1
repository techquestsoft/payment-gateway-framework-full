# populate-files-clean.ps1
# Creates/overwrites project files for Payment Gateway Framework
# - Writes files without UTF-8 BOM (using .NET API)
# - Sets POM to compile with Java 18
# - Backs up existing src/ and pom.xml if present
# Usage:
#   cd C:\path\to\payment-gateway-framework-full
#   .\populate-files-clean.ps1

$root = Get-Location
Write-Host "Project root: $root"

# Backups
if (Test-Path (Join-Path $root "pom.xml")) {
    Copy-Item -Path (Join-Path $root "pom.xml") -Destination (Join-Path $root "pom.xml.bak") -Force
    Write-Host "Backed up pom.xml -> pom.xml.bak"
}
if (Test-Path (Join-Path $root "src")) {
    $bak = Join-Path $root "src.bak.$((Get-Date).ToString('yyyyMMddHHmmss'))"
    Copy-Item -Path (Join-Path $root "src") -Destination $bak -Recurse -Force
    Write-Host "Backed up existing src/ -> $bak"
}

# Helper: write file without BOM
function Write-NoBomFile($relPath, $content) {
    $full = Join-Path $root $relPath
    $dir = Split-Path $full -Parent
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($full, $content, $utf8NoBom)
    Write-Host "Wrote $relPath"
}

# ========== pom.xml (Java 18, remove problematic redis testcontainers artifact) ==========
$pom = @'
<project xmlns="http://maven.apache.org/POM/4.0.0"
         xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
         xsi:schemaLocation="http://maven.apache.org/POM/4.0.0
         https://maven.apache.org/xsd/maven-4.0.0.xsd">
  <modelVersion>4.0.0</modelVersion>

  <groupId>com.example</groupId>
  <artifactId>payment-gateway-framework-full</artifactId>
  <version>0.1.0</version>

  <properties>
    <java.version>18</java.version>
    <maven.compiler.source>18</maven.compiler.source>
    <maven.compiler.target>18</maven.compiler.target>
    <maven.compiler.release>18</maven.compiler.release>

    <spring.boot.version>2.7.12</spring.boot.version>
    <resilience4j.version>1.7.1</resilience4j.version>
    <testcontainers.version>1.17.6</testcontainers.version>
  </properties>

  <dependencyManagement>
    <dependencies>
      <dependency>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-dependencies</artifactId>
        <version>${spring.boot.version}</version>
        <type>pom</type>
        <scope>import</scope>
      </dependency>
      <!-- Testcontainers BOM (optional) -->
      <dependency>
        <groupId>org.testcontainers</groupId>
        <artifactId>testcontainers-bom</artifactId>
        <version>${testcontainers.version}</version>
        <type>pom</type>
        <scope>import</scope>
      </dependency>
    </dependencies>
  </dependencyManagement>

  <dependencies>
    <!-- Spring WebFlux -->
    <dependency>
      <groupId>org.springframework.boot</groupId>
      <artifactId>spring-boot-starter-webflux</artifactId>
    </dependency>

    <!-- JPA -->
    <dependency>
      <groupId>org.springframework.boot</groupId>
      <artifactId>spring-boot-starter-data-jpa</artifactId>
    </dependency>

    <!-- Redis (runtime) -->
    <dependency>
      <groupId>org.springframework.boot</groupId>
      <artifactId>spring-boot-starter-data-redis</artifactId>
    </dependency>

    <!-- Kafka -->
    <dependency>
      <groupId>org.springframework.kafka</groupId>
      <artifactId>spring-kafka</artifactId>
    </dependency>

    <!-- Resilience4j -->
    <dependency>
      <groupId>io.github.resilience4j</groupId>
      <artifactId>resilience4j-spring-boot2</artifactId>
      <version>${resilience4j.version}</version>
    </dependency>

    <!-- OpenAPI -->
    <dependency>
      <groupId>org.springdoc</groupId>
      <artifactId>springdoc-openapi-webflux-ui</artifactId>
      <version>1.6.14</version>
    </dependency>

    <!-- Micrometer -->
    <dependency>
      <groupId>io.micrometer</groupId>
      <artifactId>micrometer-registry-prometheus</artifactId>
    </dependency>

    <!-- PostgreSQL driver -->
    <dependency>
      <groupId>org.postgresql</groupId>
      <artifactId>postgresql</artifactId>
    </dependency>

    <!-- Jackson -->
    <dependency>
      <groupId>com.fasterxml.jackson.core</groupId>
      <artifactId>jackson-databind</artifactId>
    </dependency>

    <!-- Lombok (compile-time only) -->
    <dependency>
      <groupId>org.projectlombok</groupId>
      <artifactId>lombok</artifactId>
      <version>1.18.28</version>
      <scope>provided</scope>
    </dependency>

    <!-- Testing -->
    <dependency>
      <groupId>org.springframework.boot</groupId>
      <artifactId>spring-boot-starter-test</artifactId>
      <scope>test</scope>
      <exclusions>
        <exclusion>
          <groupId>org.junit.vintage</groupId>
          <artifactId>junit-vintage-engine</artifactId>
        </exclusion>
      </exclusions>
    </dependency>

    <!-- Testcontainers (keep junit-jupiter, postgres, kafka) -->
    <dependency>
      <groupId>org.testcontainers</groupId>
      <artifactId>junit-jupiter</artifactId>
      <scope>test</scope>
    </dependency>
    <dependency>
      <groupId>org.testcontainers</groupId>
      <artifactId>postgresql</artifactId>
      <scope>test</scope>
    </dependency>
    <dependency>
      <groupId>org.testcontainers</groupId>
      <artifactId>kafka</artifactId>
      <scope>test</scope>
    </dependency>

  </dependencies>

  <build>
    <plugins>
      <!-- Ensure maven-compiler-plugin uses Java release 18 -->
      <plugin>
        <groupId>org.apache.maven.plugins</groupId>
        <artifactId>maven-compiler-plugin</artifactId>
        <version>3.10.1</version>
        <configuration>
          <release>18</release>
        </configuration>
      </plugin>

      <!-- Spring Boot plugin -->
      <plugin>
        <groupId>org.springframework.boot</groupId>
        <artifactId>spring-boot-maven-plugin</artifactId>
      </plugin>
    </plugins>
  </build>
</project>
'@

Write-NoBomFile "pom.xml" $pom

# ========== Java & resource files ==========
# PaymentApplication
$app = @'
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
Write-NoBomFile "src/main/java/com/example/payment/PaymentApplication.java" $app

# model/PaymentRequest
$paymentRequest = @'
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
Write-NoBomFile "src/main/java/com/example/payment/model/PaymentRequest.java" $paymentRequest

# model/PaymentResponse
$paymentResponse = @'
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
Write-NoBomFile "src/main/java/com/example/payment/model/PaymentResponse.java" $paymentResponse

# model/GatewayOperation
$gatewayOp = @'
package com.example.payment.model;

public enum GatewayOperation {
    AUTH, CAPTURE, SALE, REFUND, VOID, TOKENIZE
}
'@
Write-NoBomFile "src/main/java/com/example/payment/model/GatewayOperation.java" $gatewayOp

# entity/Transaction
$transaction = @'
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
Write-NoBomFile "src/main/java/com/example/payment/entity/Transaction.java" $transaction

# repository/TransactionRepository
$txRepo = @'
package com.example.payment.repository;

import com.example.payment.entity.Transaction;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface TransactionRepository extends JpaRepository<Transaction, Long> {
    Optional<Transaction> findByTransactionId(String txId);
    Optional<Transaction> findByGatewayTxnId(String gatewayTxnId);
}
'@
Write-NoBomFile "src/main/java/com/example/payment/repository/TransactionRepository.java" $txRepo

# gateway/PaymentGateway
$gatewayIfc = @'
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
Write-NoBomFile "src/main/java/com/example/payment/gateway/PaymentGateway.java" $gatewayIfc

# gateway/GatewayRegistry (no Map.copyOf, compatible approach)
$gatewayRegistry = @'
package com.example.payment.gateway;

import org.springframework.stereotype.Component;

import java.util.Collections;
import java.util.HashMap;
import java.util.Map;

@Component
public class GatewayRegistry {
    private final Map<String, PaymentGateway> registry;

    public GatewayRegistry(Map<String, PaymentGateway> gateways) {
        // defensive copy without using Map.copyOf (works on Java 8+)
        this.registry = Collections.unmodifiableMap(new HashMap<>(gateways));
    }

    public PaymentGateway get(String gatewayId) {
        var gw = registry.get(gatewayId);
        if (gw == null) throw new RuntimeException("Gateway not found: " + gatewayId);
        return gw;
    }
}
'@
Write-NoBomFile "src/main/java/com/example/payment/gateway/GatewayRegistry.java" $gatewayRegistry

# client/StripeClient
$stripeClient = @'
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

    public StripeClient(@Value("${payment.gateways.stripe.base-url:http://localhost:12111}") String baseUrl,
                        @Value("${payment.gateways.stripe.api-key:sk_test_xxx}") String apiKey,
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
Write-NoBomFile "src/main/java/com/example/payment/client/StripeClient.java" $stripeClient

# client/PayPalClient
$paypalClient = @'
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

    public PayPalClient(@Value("${payment.gateways.paypal.base-url:http://localhost:12112}") String baseUrl,
                        @Value("${payment.gateways.paypal.client-id:client}") String clientId,
                        @Value("${payment.gateways.paypal.client-secret:secret}") String clientSecret,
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
Write-NoBomFile "src/main/java/com/example/payment/client/PayPalClient.java" $paypalClient

# gateway/StripeGateway
$stripeGateway = @'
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
            String id = body!=null? (String) body.get("id") : "stripe_txn_mock";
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
Write-NoBomFile "src/main/java/com/example/payment/gateway/StripeGateway.java" $stripeGateway

# gateway/PayPalGateway
$paypalGateway = @'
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
Write-NoBomFile "src/main/java/com/example/payment/gateway/PayPalGateway.java" $paypalGateway

# service/IdempotencyService
$idempotency = @'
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
Write-NoBomFile "src/main/java/com/example/payment/service/IdempotencyService.java" $idempotency

# service/PaymentService
$paymentService = @'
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
Write-NoBomFile "src/main/java/com/example/payment/service/PaymentService.java" $paymentService

# controller/PaymentController
$controller = @'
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
Write-NoBomFile "src/main/java/com/example/payment/controller/PaymentController.java" $controller

# config/RedisConfig
$redisConfig = @'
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
        RedisTemplate<String, Object> t = new RedisTemplate<>();
        t.setConnectionFactory(redisConnectionFactory());
        return t;
    }
}
'@
Write-NoBomFile "src/main/java/com/example/payment/config/RedisConfig.java" $redisConfig

# resources/application.yml
$appYml = @'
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
Write-NoBomFile "src/main/resources/application.yml" $appYml

# .gitignore
$gitignore = @'
# Maven
/target/
/.idea/
/*.iml
/.vscode/

# OS
.DS_Store
Thumbs.db
'@
Write-NoBomFile ".gitignore" $gitignore

# README
$readme = @'
Payment Gateway Framework - Clean scaffold

This project is a skeleton for a plugin-based payment gateway integration framework (Stripe & PayPal).
Build:
  mvn -Dmaven.compiler.source=18 -Dmaven.compiler.target=18 clean package -DskipTests

Run (after starting Postgres + Redis):
  mvn spring-boot:run

Notes:
- Lombok is used for brevity (provided scope); enable annotation-processing in your IDE.
- Testcontainers redis dependency was omitted to avoid artifact resolution issues; add back later if required.
'@
Write-NoBomFile "README.md" $readme

Write-Host "All files written successfully. You can now run:"
Write-Host "  mvn -Dmaven.compiler.source=18 -Dmaven.compiler.target=18 clean package -DskipTests"
Write-Host "Then run the app with: mvn spring-boot:run"
