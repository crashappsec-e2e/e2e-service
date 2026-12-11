FROM 032424782345.dkr.ecr.us-east-1.amazonaws.com/golden/golang:1.26-alpine AS build
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY *.go ./
RUN CGO_ENABLED=0 go build -trimpath -ldflags="-s -w" -o /service .
FROM 032424782345.dkr.ecr.us-east-1.amazonaws.com/golden/alpine:3.23
RUN apk add --no-cache ca-certificates && adduser -D -u 10001 app
# Self-signed, cert only, so chalk reports it under _CERTIFICATES.
COPY certs/e2e-service.pem /etc/e2e-service/e2e-service.pem
COPY --from=build /service /service
USER app
EXPOSE 8080
HEALTHCHECK --interval=10s --timeout=3s CMD wget -q -O /dev/null http://127.0.0.1:${PORT:-8080}/healthz || exit 1
ENTRYPOINT ["/service"]
