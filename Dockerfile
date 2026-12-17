# Copyright Dave Verwer, Sven A. Schmidt, and other contributors.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.

# This file is based on the Vapor project's template:
# https://github.com/vapor/template-bare/blob/main/Dockerfile

# ================================
# Optional local spi-spbs-contract
# ================================
# By default the build resolves the contract package at its pinned tag. To build against a checkout instead,
# pass `--build-context spi_spbs_contract_repo=<path>` together with
# `--build-arg USE_LOCAL_SPI_SPBS_CONTRACT=true --build-arg SPI_SPBS_CONTRACT_PATH=/spi-spbs-contract`.
ARG USE_LOCAL_SPI_SPBS_CONTRACT=false

FROM scratch AS spi_spbs_contract_repo

FROM scratch AS spi-spbs-contract-copy-false
FROM scratch AS spi-spbs-contract-copy-true
COPY --from=spi_spbs_contract_repo ./ /
FROM spi-spbs-contract-copy-${USE_LOCAL_SPI_SPBS_CONTRACT} AS spi_spbs_contract_final_copy

# ================================
# Build image
# ================================
FROM registry.gitlab.com/saguaro1/spi-base:2.4.8 AS build
ARG COMPILATION_MODE="release"
ARG USE_LOCAL_SPI_SPBS_CONTRACT=false
ARG SPI_SPBS_CONTRACT_PATH=""
ENV SPI_SPBS_CONTRACT_PATH=${SPI_SPBS_CONTRACT_PATH}

# Set up a build area
WORKDIR /build

COPY --from=spi_spbs_contract_final_copy / /spi-spbs-contract

# First just resolve dependencies.
# This creates a cached layer that can be reused
# as long as your Package.swift/Package.resolved
# files do not change.
COPY ./Package.* ./
# A path dependency has no revision to pin, and a stale remote pin would make SwiftPM fetch the tag instead of
# using the local checkout, so the pins are dropped whenever the contract is local.
RUN if [ "$USE_LOCAL_SPI_SPBS_CONTRACT" = "true" ]; then rm -f Package.resolved; fi
# The two cache mounts outlive the image: SwiftPM's build directory and its package cache stay on the builder
# between builds, so a source change recompiles only what changed and nothing is fetched twice. They are locked
# because Docker may run two builds at once. Nothing in a cache mount is part of the image, so every step that
# needs what is in them has to run in the same RUN.
RUN --mount=type=cache,id=spi-server-build,target=/build/.build,sharing=locked \
    --mount=type=cache,id=swiftpm-cache,target=/root/.cache/org.swift.swiftpm,sharing=locked \
    swift package resolve --cache-path /root/.cache/org.swift.swiftpm \
    $([ -f ./Package.resolved ] && echo "--force-resolved-versions" || true)


# Copy entire repo into container
COPY . .
RUN if [ "$USE_LOCAL_SPI_SPBS_CONTRACT" = "true" ]; then rm -f Package.resolved; fi

RUN mkdir /staging

# Build everything, with optimizations, with static linking, and using jemalloc
# N.B.: The static version of jemalloc is incompatible with the static Swift runtime.
# The binary and the resource bundles are copied out in the same step that builds them, because the build
# directory is a cache mount and is not in the image.
RUN --mount=type=cache,id=spi-server-build,target=/build/.build,sharing=locked \
    --mount=type=cache,id=swiftpm-cache,target=/root/.cache/org.swift.swiftpm,sharing=locked \
    swift build -c ${COMPILATION_MODE} --cache-path /root/.cache/org.swift.swiftpm \
        --enable-experimental-prebuilts \
        -Xlinker -ljemalloc && \
    BIN_PATH="$(swift build -c ${COMPILATION_MODE} --show-bin-path)" && \
    cp "$BIN_PATH/Run" /staging/ && \
    find -L "$BIN_PATH/" -regex '.*\.resources$' -exec cp -Ra {} /staging/ \;

# Switch to the staging area
WORKDIR /staging

# Copy static swift backtracer binary to staging area
RUN cp "/usr/libexec/swift/linux/swift-backtrace-static" ./

# Copy any resources from the public directory and views directory if the directories exist
# Ensure that by default, neither the directory nor any of its contents are writable.
RUN [ -d /build/Public ] && { mv /build/Public ./Public && chmod -R a-w ./Public; } || true
RUN [ -d /build/Resources ] && { mv /build/Resources ./Resources && chmod -R a-w ./Resources; } || true

# ================================
# Run image
# ================================
FROM registry.gitlab.com/saguaro1/spi-base:2.4.8

# NB sas 2022-09-23: We're not using a dedicated `vapor` user to run the executable, because it
# makes managing the data in the checkouts volume difficult. See
# https://github.com/SwiftPackageIndex/SwiftPackageIndex-Server/pull/2038#issuecomment-1255999429
# for details.

# Create a vapor user and group with /app as its home directory
# RUN useradd --user-group --create-home --system --home-dir /app vapor

# Download the AWS global certificate for SSL connections and add it to the cert store
RUN curl -L -o /usr/local/share/ca-certificates/aws-global-bundle.crt https://truststore.pki.rds.amazonaws.com/global/global-bundle.pem && update-ca-certificates

# Switch to the new home directory
WORKDIR /app

# Copy built executable and any staged resources from builder
# NB sas 2022-09-23: See above why we're not using the `vapor` user
# COPY --from=build --chown=vapor:vapor /staging /app
COPY --from=build /staging /app

# Provide configuration needed by the built-in crash reporter and some sensible default behaviors.
# NB: SWIFT_BACKTRACE is being set via our environment variables so it can be changed without a rebuild
ENV SWIFT_ROOT=/usr

# Ensure all further commands run as the vapor user
# NB sas 2022-09-23: See above why we're not using the `vapor` user
# USER vapor:vapor

# Let Docker bind to port 8080
EXPOSE 8080

# Start the Vapor service when the image is run, default to listening on 8080 in production environment
ENTRYPOINT ["./Run"]
CMD ["serve", "--env", "production", "--hostname", "0.0.0.0", "--port", "8080"]
