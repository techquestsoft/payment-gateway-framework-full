package com.example.payment.service;

import com.example.payment.model.PaymentResponse;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.data.redis.core.ReactiveStringRedisTemplate;
import org.springframework.stereotype.Service;
import reactor.core.publisher.Mono;

import java.time.Duration;
import java.util.Objects;

@Service("idempotencyServiceWorking")/**
 * IdempotencyService
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class IdempotencyService {

    private static final Logger log = LoggerFactory.getLogger(IdempotencyService.class);

    private final ReactiveStringRedisTemplate redis;
    private final ObjectMapper objectMapper;

    private static final String LOCK_KEY_PREFIX = "idem:lock:";
    private static final String RESP_KEY_PREFIX = "idem:response:";
    private static final Duration LOCK_TTL = Duration.ofSeconds(60);
    private static final Duration RESP_TTL = Duration.ofHours(24);

    /**
     * IdempotencyService - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public IdempotencyService(ReactiveStringRedisTemplate redis, ObjectMapper objectMapper) {
        this.redis = redis;
        this.objectMapper = objectMapper;
    }

    /**
     * tryRegister - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<Boolean> tryRegister(String idempotencyKey) {
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            return Mono.just(false);
        }
        String lockKey = LOCK_KEY_PREFIX + idempotencyKey;
        return redis.opsForValue().setIfAbsent(lockKey, "1")
                .flatMap(acquired -> {
                    if (Boolean.TRUE.equals(acquired)) {
                        return redis.expire(lockKey, LOCK_TTL).thenReturn(true);
                    } else {
                        return Mono.just(false);
                    }
                })
                .onErrorResume(ex -> {
                    log.warn("Redis error tryRegister key={}, error={}", idempotencyKey, ex.toString());
                    return Mono.just(false);
                });
    }

    /**
     * storeResponse - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<Void> storeResponse(String idempotencyKey, PaymentResponse resp) {
        if (idempotencyKey == null || idempotencyKey.isBlank() || resp == null) {
            return Mono.empty();
        }
        String respKey = RESP_KEY_PREFIX + idempotencyKey;
        try {
            String json = objectMapper.writeValueAsString(resp);
            return redis.opsForValue().set(respKey, json, RESP_TTL)
                    .then()
                    .doOnSuccess(v -> log.debug("Stored idempotency response for key={}", idempotencyKey))
                    .onErrorResume(ex -> {
                        log.warn("Failed to store idempotency response key={}, error={}", idempotencyKey, ex.toString());
                        return Mono.empty();
                    });
        } catch (Exception e) {
            log.warn("Serialization error storing idempotency for key={}, error={}", idempotencyKey, e.toString());
            return Mono.empty();
        }
    }

    /**
     * getResponse - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<PaymentResponse> getResponse(String idempotencyKey) {
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            return Mono.empty();
        }
        String respKey = RESP_KEY_PREFIX + idempotencyKey;
        return redis.opsForValue().get(respKey)
                .flatMap(json -> {
                    if (json == null) return Mono.empty();
                    try {
                        PaymentResponse pr = objectMapper.readValue(json, PaymentResponse.class);
                        return Mono.just(pr);
                    } catch (Exception e) {
                        log.warn("Deserialization error for idempotency key={}, error={}", idempotencyKey, e.toString());
                        return Mono.empty();
                    }
                })
                .onErrorResume(ex -> {
                    log.warn("Redis error getResponse key={}, error={}", idempotencyKey, ex.toString());
                    return Mono.empty();
                });
    }

    /**
     * releaseLock - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<Void> releaseLock(String idempotencyKey) {
        if (idempotencyKey == null || idempotencyKey.isBlank()) {
            return Mono.empty();
        }
        String lockKey = LOCK_KEY_PREFIX + idempotencyKey;
        return redis.delete(lockKey)
                .doOnSuccess(count -> log.debug("Released lock for key={}, deletedCount={}", idempotencyKey, Objects.toString(count)))
                .onErrorResume(ex -> {
                    log.warn("Failed to release lock for key={}, error={}", idempotencyKey, ex.toString());
                    return Mono.empty();
                })
                .then();
    }
}

