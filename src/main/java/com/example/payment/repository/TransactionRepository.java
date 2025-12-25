package com.example.payment.repository;

import com.example.payment.entity.Transaction;
import org.springframework.data.r2dbc.repository.R2dbcRepository;
import org.springframework.data.r2dbc.repository.Modifying;
import org.springframework.data.r2dbc.repository.Query;
import reactor.core.publisher.Mono;

import java.time.OffsetDateTime;
import java.util.UUID;
/**

 * TransactionRepository

 *

 * <p>Class-level documentation (added automatically).

 * Responsibilities:

 * - Describe purpose of the class here.

 *</p>

 */

public interface TransactionRepository extends R2dbcRepository<Transaction, UUID> {
    Mono<Transaction> findByIdempotencyKey(String idempotencyKey);

    // FIX: Custom update for SUCCESS/FAILED status with gateway ID
    @Modifying
    @Query("UPDATE transactions SET status = :status, updated_at = :updatedAt, gateway_txn_id = :gatewayTxnId WHERE id = :id")
    Mono<Integer> updateStatusAndGatewayId(UUID id, String status, OffsetDateTime updatedAt, String gatewayTxnId);

    // FIX: Custom update for IN_PROGRESS/FAILED status without gateway ID
    @Modifying
    @Query("UPDATE transactions SET status = :status, updated_at = :updatedAt WHERE id = :id")
    Mono<Integer> updateStatus(UUID id, String status, OffsetDateTime updatedAt);
}
