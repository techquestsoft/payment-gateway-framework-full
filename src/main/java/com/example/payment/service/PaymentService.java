package com.example.payment.service;

import com.example.payment.entity.Transaction;
import com.example.payment.gateway.GatewayRegistry;
import com.example.payment.gateway.PaymentGateway;
import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.repository.TransactionRepository;
import io.github.resilience4j.circuitbreaker.CircuitBreakerRegistry;
import io.github.resilience4j.reactor.circuitbreaker.operator.CircuitBreakerOperator;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.r2dbc.core.DatabaseClient;
import org.springframework.data.r2dbc.core.R2dbcEntityTemplate;
import org.springframework.stereotype.Service;
import reactor.core.publisher.Mono;
import reactor.util.retry.Retry;

import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.UUID;

/**
 * Robust reactive payment orchestration service.
 *
 * Key behavior:
 *  - Use R2dbcEntityTemplate.insert(...) to force an INSERT (not an UPDATE) for new transactions.
 *  - On duplicate idempotency-key constraint, load the existing transaction by idempotency_key.
 *  - Before any UPDATE, confirm the row exists via findById(...). If missing, avoid UPDATE and return IN_PROGRESS.
 *  - Store idempotency responses via IdempotencyService (reactive).
 */
@Service/**
 * PaymentService
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PaymentService {
    private static final Logger log = LoggerFactory.getLogger(PaymentService.class);

    private final GatewayRegistry gatewayRegistry;
    private final IdempotencyService idempotencyService;
    private final TransactionRepository txRepo;
    private final R2dbcEntityTemplate r2dbcTemplate;
    private final CircuitBreakerRegistry cbRegistry;

    // retry policy for transient network issues (2 retries -> total 3 attempts)
    private final Retry retryPolicy = Retry.backoff(2, Duration.ofMillis(200))
            .filter(throwable -> !(throwable instanceof io.github.resilience4j.circuitbreaker.CallNotPermittedException));

    /**
     * PaymentService - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public PaymentService(GatewayRegistry gatewayRegistry,
                          IdempotencyService idempotencyService,
                          TransactionRepository txRepo,
                          R2dbcEntityTemplate r2dbcTemplate,
                          CircuitBreakerRegistry cbRegistry) {
        this.gatewayRegistry = gatewayRegistry;
        this.idempotencyService = idempotencyService;
        this.txRepo = txRepo;
        this.r2dbcTemplate = r2dbcTemplate;
        this.cbRegistry = cbRegistry;
    }

    /**
     * process - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<PaymentResponse> process(PaymentRequest req) {
        String idempotencyKey = req.getIdempotencyKey();

        if (idempotencyKey != null && !idempotencyKey.isBlank()) {
            return idempotencyService.getResponse(idempotencyKey)
                    .flatMap(resp -> {
                        log.debug("Idempotency cache hit for key={}", idempotencyKey);
                        return Mono.just(resp);
                    })
                    .switchIfEmpty(Mono.defer(() -> processFresh(req, idempotencyKey)));
        } else {
            return processFresh(req, null);
        }
    }

    /**
     * processFresh - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    private Mono<PaymentResponse> processFresh(PaymentRequest req, String idempotencyKey) {
        PaymentGateway gateway;
        try {
            gateway = gatewayRegistry.get(req.getGatewayId());
        } catch (RuntimeException ex) {
            log.warn("Unknown gateway requested: {}", req.getGatewayId());
            return Mono.just(PaymentResponse.failed("Unknown gateway: " + req.getGatewayId()));
        }

        // Try to acquire idempotency lock (SETNX style)
        return idempotencyService.tryRegister(idempotencyKey)
                .flatMap(acquired -> {
                    if (!acquired) {
                        // Another worker is processing; return stored response or IN_PROGRESS
                        return idempotencyService.getResponse(idempotencyKey)
                                .switchIfEmpty(Mono.defer(() -> Mono.just(PaymentResponse.inProgress("Request in progress or previously submitted"))));
                    }

                    // Prepare a transaction entity (generate UUID in Java)
                    Transaction toInsert = Transaction.builder()
                            .id(UUID.randomUUID())
                            .gatewayId(req.getGatewayId())
                            .operation(req.getOperation() != null ? req.getOperation().name() : null)
                            .amount(req.getAmount())
                            .currency(req.getCurrency())
                            .status("INIT")
                            .idempotencyKey(idempotencyKey)
                            .createdAt(OffsetDateTime.now())
                            .updatedAt(OffsetDateTime.now())
                            .build();

                    // Force INSERT using R2dbcEntityTemplate.insert(...)
                    return r2dbcTemplate.insert(Transaction.class)
                            .using(toInsert)
                            .onErrorResume(ex -> {
                                // Handle duplicate idempotency key (unique constraint)
                                if (isDuplicateIdempotencyKeyError(ex)) {
                                    log.warn("Duplicate idempotency key during insert: {}", idempotencyKey);
                                    return txRepo.findByIdempotencyKey(idempotencyKey)
                                            .switchIfEmpty(Mono.defer(() -> {
                                                // odd race: constraint hit but no row found - return IN_PROGRESS
                                                log.warn("Constraint triggered but no row found for idempotencyKey={}", idempotencyKey);
                                                return Mono.just(Transaction.builder()
                                                        .idempotencyKey(idempotencyKey)
                                                        .status("IN_PROGRESS")
                                                        .build());
                                            }));
                                }
                                return Mono.error(ex);
                            })
                            .flatMap(inserted -> {
                                // If inserted entity doesn't have id (very unlikely since we set it), treat as IN_PROGRESS
                                if (inserted == null || inserted.getId() == null) {
                                    log.warn("Insert returned null or null id for idempotencyKey={}", idempotencyKey);
                                    return Mono.just(PaymentResponse.inProgress("Request in progress or previously submitted"));
                                }

                                // Defensive read to ensure the row is present in DB
                                UUID txId = inserted.getId();
                                return txRepo.findById(txId)
                                        .flatMap(existing -> callGatewayAndPersist(req, existing, gateway, idempotencyKey))
                                        .switchIfEmpty(Mono.defer(() -> {
                                            log.warn("Inserted tx id={} not found on subsequent read; returning IN_PROGRESS", txId);
                                            return Mono.just(PaymentResponse.inProgress("Request in progress or previously submitted"));
                                        }));
                            });
                });
    }

    /**
     * callGatewayAndPersist - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    private Mono<PaymentResponse> callGatewayAndPersist(PaymentRequest req,
                                                        Transaction existingTx,
                                                        PaymentGateway gateway,
                                                        String idempotencyKey) {
        String cbName = req.getGatewayId() + "-gateway";
        io.github.resilience4j.circuitbreaker.CircuitBreaker cb = cbRegistry.circuitBreaker(cbName);

        Mono<PaymentResponse> gwCall = gateway.execute(req)
                .timeout(Duration.ofSeconds(15))
                .transformDeferred(CircuitBreakerOperator.of(cb))
                .retryWhen(retryPolicy);

        return gwCall.flatMap(resp -> {
            // Map gateway response into the persisted transaction and attempt safe update (read -> update -> save)
            existingTx.setGatewayTxnId(resp.getGatewayTxnId());
            existingTx.setStatus(resp.isSuccess() ? "SUCCESS" : "FAILED");
            existingTx.setResponseCode(resp.getErrorCode());
            existingTx.setUpdatedAt(OffsetDateTime.now());

            UUID txId = existingTx.getId();

            return txRepo.findById(txId)
                    .flatMap(row -> {
                        row.setGatewayTxnId(existingTx.getGatewayTxnId());
                        row.setStatus(existingTx.getStatus());
                        row.setResponseCode(existingTx.getResponseCode());
                        row.setUpdatedAt(existingTx.getUpdatedAt());
                        return txRepo.save(row);
                    })
                    .switchIfEmpty(Mono.defer(() -> {
                        // Row disappeared between insert and update; do not throw; return response (and store idempotency).
                        log.warn("Attempted to update tx id={} but row not found; skipping DB update.", txId);
                        return Mono.just(existingTx);
                    }))
                    .flatMap(t -> {
                        if (idempotencyKey != null) {
                            return idempotencyService.storeResponse(idempotencyKey, resp)
                                    .then(idempotencyService.releaseLock(idempotencyKey))
                                    .thenReturn(resp);
                        }
                        return Mono.just(resp);
                    });
        }).onErrorResume(ex -> {
            // Gateway call failed: try to mark the transaction as ERROR if it still exists.
            log.warn("Gateway call failed for gateway={}, ex={}", req.getGatewayId(), ex.toString());
            existingTx.setStatus("ERROR");
            existingTx.setResponseCode(ex.getClass().getSimpleName());
            existingTx.setUpdatedAt(OffsetDateTime.now());

            UUID id = existingTx.getId();
            return txRepo.findById(id)
                    .flatMap(row -> {
                        row.setStatus(existingTx.getStatus());
                        row.setResponseCode(existingTx.getResponseCode());
                        row.setUpdatedAt(existingTx.getUpdatedAt());
                        return txRepo.save(row);
                    })
                    .switchIfEmpty(Mono.defer(() -> {
                        log.warn("Could not mark tx id={} as ERROR because row no longer exists.", id);
                        return Mono.just(existingTx);
                    }))
                    .flatMap(t -> {
                        if (idempotencyKey != null) {
                            PaymentResponse failed = PaymentResponse.failed("Gateway error: " + ex.getMessage());
                            return idempotencyService.storeResponse(idempotencyKey, failed)
                                    .then(idempotencyService.releaseLock(idempotencyKey))
                                    .thenReturn(PaymentResponse.failed("Gateway call failed: " + ex.getMessage()));
                        }
                        return Mono.just(PaymentResponse.failed("Gateway call failed: " + ex.getMessage()));
                    });
        });
    }

    /**
     * Heuristic: determine whether the exception indicates a duplicate-key (idempotency) constraint.
     */
    private boolean isDuplicateIdempotencyKeyError(Throwable ex) {
        if (ex == null) return false;
        Throwable cause = ex;
        while (cause.getCause() != null) cause = cause.getCause();
        String msg = cause.getMessage() != null ? cause.getMessage().toLowerCase() : "";
        return msg.contains("idempotency_key") || msg.contains("duplicate key value") || msg.contains("23505");
    }
}

