# Build stage
FROM elixir:1.15-alpine AS build

# Install build dependencies
RUN apk add --no-cache build-base git

# Set working directory
WORKDIR /app

# Install hex and rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Set build environment
ENV MIX_ENV=prod

# Copy mix files
COPY mix.exs mix.lock ./

# Install dependencies
RUN mix deps.get --only prod
RUN mix deps.compile

# Copy application code
COPY lib ./lib

# Compile application
RUN mix compile

# Create release
RUN mix release

# Runtime stage
FROM alpine:3.18

# Install runtime dependencies
RUN apk add --no-cache \
    ncurses-libs \
    libstdc++ \
    openssl

# Create non-root user
RUN addgroup -g 1000 boss && \
    adduser -D -u 1000 -G boss boss

# Set working directory
WORKDIR /app

# Copy release from build stage
COPY --from=build --chown=boss:boss /app/_build/prod/rel/boss_service ./

# Switch to non-root user
USER boss

# Expose port
EXPOSE 8005

# Set environment
ENV PORT=8005

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD nc -z localhost 8005 || exit 1

# Start the application
CMD ["bin/boss_service", "start"]
