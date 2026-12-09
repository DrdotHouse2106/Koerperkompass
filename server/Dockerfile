# Baut die Server-Binary ohne CGO und packt sie in ein minimales Image (mit CA-Zertifikaten für die Claude API).
# Der Go-Compiler läuft immer auf der Plattform des Bau-Rechners und übersetzt für das Ziel (amd64 oder arm64) –
# das spart die langsame Emulation.
FROM --platform=$BUILDPLATFORM golang:1.26-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY . .
ARG VERSION=dev
ARG TARGETOS TARGETARCH
RUN CGO_ENABLED=0 GOOS=${TARGETOS:-linux} GOARCH=${TARGETARCH} go build -trimpath -ldflags "-s -w -X main.version=${VERSION}" -o /koerperkompass .

FROM gcr.io/distroless/static-debian12
COPY --from=build /koerperkompass /koerperkompass
ENV KK_DB=/data/koerperkompass.db PORT=8080
VOLUME /data
EXPOSE 8080
ENTRYPOINT ["/koerperkompass"]
