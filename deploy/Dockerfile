# The game server. Build from the repository root:
#   docker build -f deploy/Dockerfile -t noobducky .
FROM golang:1.27.5 AS build
ENV GOTOOLCHAIN=local CGO_ENABLED=0
WORKDIR /src/server
COPY server/go.mod server/go.sum ./
RUN go mod download
COPY server/ ./
RUN go build -trimpath -ldflags="-s -w" -o /out/api ./cmd/api

FROM alpine:3.22
# Alpine brings the CA certificates for Google, Apple and the mail server, and
# the wget that checks the server's health.
RUN adduser -D -u 10001 noobducky
COPY --from=build /out/api /usr/local/bin/api
COPY config/cosmetics.json /app/cosmetics.json
ENV ORDEK_COSMETICS=/app/cosmetics.json
USER noobducky
EXPOSE 8080
CMD ["api"]
