FROM alpine:3.22

# 0.22.x a propósito: a partir de 0.23 cambia el formato de los admins y la API.
ARG PB_VERSION=0.22.57
ARG TARGETARCH

RUN apk add --no-cache ca-certificates sqlite openssl \
 && case "$TARGETARCH" in \
      arm64) sum=ce47836d979c75e9f2616b94607a43fe38b77812786ff41dcd63e7b9dadbb5c9 ;; \
      amd64) sum=c1192ffbb40f8c82e5cbab42d9f6385be149870a1cf185c7585bf9b3d648d1d8 ;; \
      *) echo "Arquitectura no soportada: $TARGETARCH" >&2; exit 1 ;; \
    esac \
 && wget -q -O /tmp/pb.zip "https://github.com/pocketbase/pocketbase/releases/download/v${PB_VERSION}/pocketbase_${PB_VERSION}_linux_${TARGETARCH}.zip" \
 && echo "$sum  /tmp/pb.zip" | sha256sum -c - \
 && unzip -q /tmp/pb.zip pocketbase -d /pb \
 && rm /tmp/pb.zip

WORKDIR /pb
COPY init-data.sh /pb/init-data.sh

EXPOSE 8090
CMD ["./pocketbase", "serve", "--http=0.0.0.0:8090"]
