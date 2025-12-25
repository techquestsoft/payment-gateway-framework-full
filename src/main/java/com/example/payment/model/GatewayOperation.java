package com.example.payment.gateway;

/**
 * Supported gateway operations.
 */
public enum GatewayOperation {
    AUTHORIZATION,   // Authorize only
    CAPTURE,         // Capture previously authorized
    SALE,            // Auth + Capture (immediate sale)
    REFUND,          // Full or partial refund
    VOID,            // Void an authorization
    RECURRING,       // Start recurring/subscription
    TOKENIZE         // Tokenize payment method
}
