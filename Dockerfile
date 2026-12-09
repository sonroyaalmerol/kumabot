# --- Stage 1: build Go app against Debian Sid FFmpeg (8.0) ---
FROM golang:1.26-trixie AS builder

WORKDIR /app

# Add Debian Sid for FFmpeg 8.0 (required by go-astiav v0.40.0+)
RUN echo 'deb http://deb.debian.org/debian sid main' > /etc/apt/sources.list.d/sid.list && \
  apt-get update && apt-get install -y --no-install-recommends \
  -t sid \
  pkg-config \
  libavdevice-dev \
  libavcodec-dev \
  libavformat-dev \
  libavutil-dev \
  libswresample-dev \
  libswscale-dev \
  libavfilter-dev \
  libopus-dev \
  && rm -rf /var/lib/apt/lists/*

# Go modules
COPY go.mod go.sum ./
RUN go mod download

# App source
COPY . .

# Enable CGO so go-astiav links to system FFmpeg
ENV CGO_ENABLED=1

# Build
RUN go build -ldflags "-s -w" -o /out/kumabot ./cmd/kumabot


# --- Stage 2: runtime with Sid FFmpeg 8.0 libs ---
FROM debian:sid-slim

RUN apt-get update && apt-get install -y --no-install-recommends \
  ca-certificates \
  curl \
  unzip \
  tzdata \
  libavcodec62 \
  libavformat62 \
  libavutil60 \
  libswresample6 \
  libswscale9 \
  libavfilter11 \
  libavdevice62 \
  libopus0 \
  && case "$(dpkg --print-architecture)" in \
  arm64) DENO_ASSET=deno-aarch64-unknown-linux-gnu ;; \
  armhf) apt-get install -y --no-install-recommends nodejs ;; \
  *) DENO_ASSET=deno-x86_64-unknown-linux-gnu ;; \
  esac \
  && if [ -n "${DENO_ASSET:-}" ]; then curl -fsSL -o /tmp/deno.zip \
  "https://github.com/denoland/deno/releases/latest/download/$DENO_ASSET.zip" \
  && unzip -q /tmp/deno.zip -d /tmp/deno \
  && mv /tmp/deno/deno /usr/local/bin/deno \
  && chmod 0755 /usr/local/bin/deno \
  && rm -rf /tmp/deno /tmp/deno.zip; fi \
  && case "$(dpkg --print-architecture)" in \
  arm64) YTDLP_ASSET=yt-dlp_linux_aarch64 ;; \
  armhf) YTDLP_ASSET=yt-dlp_linux_armv7l ;; \
  *) YTDLP_ASSET=yt-dlp_linux ;; \
  esac \
  && curl -fsSL -o /usr/local/bin/yt-dlp \
  "https://github.com/yt-dlp/yt-dlp/releases/latest/download/$YTDLP_ASSET" \
  && chmod 0755 /usr/local/bin/yt-dlp \
  && apt-get purge -y curl unzip \
  && apt-get autoremove -y \
  && rm -rf /var/lib/apt/lists/*

# Non-root user
RUN useradd -m -u 10001 kumabot
USER kumabot

WORKDIR /app
ENV DATA_DIR=/app/data
RUN mkdir -p /app/data

# Copy app binary
COPY --from=builder /out/kumabot /usr/local/bin/kumabot

# App envs
ENV REGISTER_COMMANDS_ON_BOT=false

ENTRYPOINT ["/usr/local/bin/kumabot"]
