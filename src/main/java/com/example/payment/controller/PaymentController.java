package com.example.payment.controller;

import com.example.payment.model.PaymentRequest;
import com.example.payment.model.PaymentResponse;
import com.example.payment.service.PaymentService;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.ResponseEntity;
import org.springframework.validation.annotation.Validated;
import org.springframework.web.bind.annotation.*;
import reactor.core.publisher.Mono;

import javax.validation.Valid;

/**
 * REST controller exposing the Payments API.
 *
 * <p>This controller is deliberately minimal — it validates the incoming request and delegates the
 * orchestration to {@link PaymentService}. The API is reactive and returns a {@link Mono} of an HTTP
 * response (status + body).
 */
@RestController
@RequestMapping("/api/v1/payments")
@Validated/**
 * PaymentController
 *
 * <p>Class-level documentation (added automatically).
 * Responsibilities:
 * - Describe purpose of the class here.
 *</p>
 */
public class PaymentController {

    private static final Logger log = LoggerFactory.getLogger(PaymentController.class);

    private final PaymentService paymentService;

    /**
     * PaymentController - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public PaymentController(PaymentService paymentService) {
        this.paymentService = paymentService;
    }

    /**
     * Create / process a payment request.
     *
     * <p>Behaviour:
     * <ul>
     *   <li>200 OK — success</li>
     *   <li>202 Accepted — accepted/in-progress (idempotent race)</li>
     *   <li>4xx — invalid request</li>
     *   <li>5xx — server error</li>
     * </ul>
     *
     * @param request validated payment request object (JSON)
     * @return reactive ResponseEntity with {@link PaymentResponse}
     */
    @PostMapping
    /**
     * create - method (auto Javadoc).
     *
     * <p>Brief description of what this method does.</p>
     *
     * @return Mono/void/appropriate type (documented automatically)</p>
     */
    public Mono<ResponseEntity<PaymentResponse>> create(@Valid @RequestBody PaymentRequest request) {
        return paymentService.process(request)
                .map(resp -> {
                    int status = resp.isSuccess() ? 200 : (resp.isInProgress() ? 202 : 503);
                    return ResponseEntity.status(status).body(resp);
                })
                .onErrorResume(ex -> {
                    log.error("Unexpected error processing payment", ex);
                    PaymentResponse pr = PaymentResponse.failed("Internal server error");
                    return Mono.just(ResponseEntity.status(500).body(pr));
                });
    }
}

