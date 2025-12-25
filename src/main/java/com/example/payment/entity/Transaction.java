package com.example.payment.entity;

import lombok.*;
import org.springframework.data.annotation.Id;
import org.springframework.data.relational.core.mapping.Table;
import org.springframework.data.relational.core.mapping.Column;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.UUID;

/**
 * R2DBC-mapped Transaction entity representing the transactions table.
 *
 * <p>Notes:
 * <ul>
 *   <li>The {@code id} is a Java-side UUID to avoid needing DB-side UUID extension in local tests.</li>
 *   <li>Builder + no-args + all-args allow easy construction and testability.</li>
 * </ul>
 */
@Data
@Builder(toBuilder = true)
@NoArgsConstructor
@AllArgsConstructor
@Table("transactions")/**
 * Transaction
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class Transaction {

    /** Primary key (UUID). */
    @Id
    private UUID id;

    /** Logical gateway id (e.g. "stripe"). */
    @Column("gateway_id")
    private String gatewayId;

    /** Operation (SALE, REFUND, etc). */
    private String operation;

    /** Amount (numeric). */
    private BigDecimal amount;

    /** Currency (ISO code). */
    private String currency;

    /** Status: INIT, IN_PROGRESS, SUCCESS, FAILED, ERROR */
    private String status;

    /** Gateway-provided transaction id (if any). */
    @Column("gateway_txn_id")
    private String gatewayTxnId;

    /** Response code or short failure code. */
    @Column("response_code")
    private String responseCode;

    /** Unique idempotency key (if provided). Indexed with unique constraint in DB. */
    @Column("idempotency_key")
    private String idempotencyKey;

    /** Creation timestamp. */
    @Column("created_at")
    private OffsetDateTime createdAt;

    /** Last update timestamp. */
    @Column("updated_at")
    private OffsetDateTime updatedAt;
}

