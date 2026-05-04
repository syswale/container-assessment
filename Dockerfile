# STAGE 1: Builder
FROM golang:1.25-alpine AS builder

# Set the working directory
WORKDIR /app

COPY go.mod go.sum* ./
RUN go mod download


COPY . .

# Compile the Golang binary statically
RUN CGO_ENABLED=0 GOOS=linux go build -o app ./cmd/api


# STAGE 2: Production
FROM alpine:latest

# Install curl for the healthcheck
RUN apk --no-cache add curl ca-certificates

WORKDIR /app

# Create a secure non-root user and group
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# Copy ONLY the compiled binary from the builder stage
COPY --from=builder /app/app .

COPY --from=builder /app/.env.example ./.env

# Ensure the non-root user owns the binary
RUN chown -R appuser:appgroup /app

# Switch to the non-root user for all subsequent commands (Security Best Practice)
USER appuser

# Expose the application port
EXPOSE 8080

# Configure the Healthcheck per requirements
HEALTHCHECK --interval=30s --timeout=5s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:8080/health || exit 1

# Command to execute the binary
CMD ["./app"]
