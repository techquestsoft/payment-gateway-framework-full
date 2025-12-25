# 💳 Payment Gateway Framework

A reactive, non-blocking payment orchestration framework built using Spring WebFlux, R2DBC, Redis, and Resilience4j. It supports Stripe and PayPal integrations with idempotency protection, circuit breakers, and retry handling.

---

## 📘 Overview

### Key Features

- Reactive non-blocking Spring WebFlux architecture
- Stripe and PayPal gateway integrations via WebClient
- Idempotency-safe payment processing
- R2DBC with PostgreSQL (async I/O)
- Redis for idempotency and locking
- Circuit breaker and retry with Resilience4j
- Docker-based local setup

---

## 🧰 Tech Stack

- Java 18
- Spring Boot 2.7 (WebFlux)
- PostgreSQL (R2DBC)
- Redis
- Resilience4j
- Docker
- Maven

---

## ⚙️ Prerequisites

- Java 11+
- Maven
- Docker

---

## 🐳 Local Infrastructure (Docker)

### Start PostgreSQL

```bash
docker run -d --name pg-payments \
  -e POSTGRES_USER=payments \
  -e POSTGRES_PASSWORD=payments \
  -e POSTGRES_DB=payments \
  -p 5432:5432 postgres:14
```

### Start Redis

```bash
docker run -d --name redis-payments -p 6379:6379 redis:6
```

Start if stopped:

```bash
docker start pg-payments
docker start redis-payments
```

Check:

```bash
docker ps
```

---

## 🗄 Database Setup

```bash
docker exec -it pg-payments psql -U payments -d payments
```

```sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS transactions (
  id UUID DEFAULT uuid_generate_v4() PRIMARY KEY,
  gateway_id VARCHAR(64),
  operation VARCHAR(32),
  amount NUMERIC(18,2),
  currency VARCHAR(8),
  status VARCHAR(32),
  gateway_txn_id VARCHAR(64),
  response_code VARCHAR(128),
  idempotency_key VARCHAR(64) UNIQUE,
  created_at TIMESTAMP DEFAULT NOW()
);
```

---

## 🔨 Build

```bash
mvn clean package -DskipTests
```

---

## ▶️ Run

```bash
mvn spring-boot:run -Dspring-boot.run.profiles=mock-stripe "-Dspring-boot.run.jvmArguments=-Duser.timezone=Asia/Kolkata"
```

---

## 📤 Test Request

Create `payload.json`:

```json
{
  "gatewayId": "stripe",
  "operation": "SALE",
  "amount": 10.00,
  "currency": "USD",
  "paymentMethod": {"type":"card","last4":"4242"},
  "idempotencyKey": "test-idem-1",
  "async": false
}
```

Send:

```bash
curl -v -X POST http://localhost:8080/api/v1/payments \
  -H "Content-Type: application/json" \
  --data-binary "@payload.json"
```

---

## 🔍 Verify

PostgreSQL:

```sql
SELECT id, idempotency_key, status, gateway_txn_id, created_at
FROM transactions
WHERE idempotency_key = 'test-idem-1';
```

Redis:

```bash
docker exec -it redis-payments redis-cli
SCAN 0 MATCH "idem:*"
```

---

## 🛠 Troubleshooting

Free port 8080:

```powershell
Get-NetTCPConnection -LocalPort 8080
Stop-Process -Id <pid>
```

Clear idempotency:

```bash
docker exec -it redis-payments redis-cli DEL idem:test-idem-1
docker exec -it pg-payments psql -U payments -d payments \
  -c "DELETE FROM transactions WHERE idempotency_key='test-idem-1';"
```

---

## 📜 License

MIT
